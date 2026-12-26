{-# LANGUAGE ExistentialQuantification #-}
{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE ScopedTypeVariables #-}
-- | GHC's syntax trees as text: what the parser, the renamer and the type checker made. `fhc.exact.core.SyntaxDump` reads it.
--
-- A node is its constructor's name and its fields, in GHC's order. The walk is generic; `handlers` has the types that are written
-- in their own way, and `skipped` those that nobody needs (annotations, tokens, docs), of which only `_` remains. `L SPAN` comes before
-- a thing with a place. `src/exact/hs/tree.blood` says for each constructor what its fields are.
module Syntax (Tree (env), newTree, tree_, save, Renamed (Renamed), Typechecked (Typechecked), Checker (Checker), writeParsed, writeRenamed, writeTypechecked) where

import Control.Monad
import qualified Data.ByteString as B
import Data.Data hiding (Fixity, TyCon, tyConName)
import qualified Data.Data as D
import Data.IORef
import qualified Data.List.NonEmpty as NE
import qualified Data.Map.Strict as M
import Data.Maybe
import qualified Data.Set as S
import Data.String (fromString)
import Data.Word (Word64)

import GHC.Builtin.Names (basicKnownKeyNames, negateName)
import GHC.Builtin.Names.TH (templateHaskellNames)
import GHC.Builtin.Types (wiredInTyCons, word8TyCon)
import GHC.Builtin.Types.Prim (primTyCons)
import GHC.Core (CoreExpr)
import GHC.Core.ConLike
import GHC.Core.DataCon (DataCon, dataConName)
import GHC.Core.FamInstEnv (FamInst)
import GHC.Core.InstEnv (ClsInst)
import GHC.Core.PatSyn
import GHC.Core.TyCo.Rep (Coercion, Type)
import GHC.Core.TyCon (TyCon, tyConDataCons, tyConName, tyConRepName_maybe)
import GHC.Data.Bag
import GHC.Hs
import GHC.Tc.Types.Evidence
import GHC.Types.CompleteMatch
import GHC.Types.CostCentre
import GHC.Types.CostCentre.State (unCostCentreIndex)
import GHC.Types.Fixity.Env (FixItem (..))
import GHC.Types.ForeignCall
import GHC.Types.Id
import GHC.Types.Id.Make (wiredInIds)
import GHC.Types.Name
import GHC.Types.Name.Reader
import GHC.Types.Name.Set
import GHC.Types.SourceText
import GHC.Types.SrcLoc
import GHC.Types.Tickish
import GHC.Types.TyThing
import GHC.Types.Unique (Unique)
import GHC.Types.Unique.DSet (uniqDSetToList)
import GHC.Types.Unique.Set
import GHC.Unit.Module (Module, UnitId)
import GHC.Unit.Types (unitIdFS)

import Core
import Out

-- | What to do with a type. Worked out once for each type that appears.
data Kind
  = Skip  -- ^ Write `_`.
  | forall b. Typeable b => Own (b -> IO ())
  | List | Bagged | Several | Located
  | First  -- ^ Write the first field alone.
  | Plain  -- ^ Write the constructor and the fields.

data Tree = Tree { env :: Env, kinds :: IORef (M.Map TypeRep Kind), extra :: IORef [Name] }

newTree :: IO Tree
newTree = Tree <$> (newSpanned >>= newEnv) <*> newIORef M.empty <*> newIORef []

-- | Types of which only `_` is written.
skipped :: TypeRep -> Bool
skipped t
  | name_ `S.member` never = True
  | name_ == "GenLocated", [l, _] <- args, D.tyConName (typeRepTyCon l) == "TokenLocation" = True
  | name_ `S.member` containers = not (null args) && all skipped (if name_ == "GenLocated" then drop 1 args else args)
  | name_ == "WithHsDocIdentifiers", a : _ <- args = skipped a
  | otherwise = False
  where
    (c, args) = splitTyConApp t
    name_ = D.tyConName c
    containers = S.fromList ["Maybe", "[]", "List", "(,)", "Tuple2", "GenLocated", "NonEmpty", "Bag"]
    never = S.fromList
      [ "NoExtField", "DataConCantHappen", "EpAnn", "EpAnnComments", "EpaLocation", "AnnSortKey", "LayoutInfo", "HsToken", "HsUniToken", "HsLinearArrowTokens"
      , "HsDocString", "DocDecl", "TcLclEnv", "ThModFinalizers", "GenTickish", "RealSrcSpan", "GenUnit" ]

kindOf :: Tree -> TypeRep -> IO Kind
kindOf tree t = M.lookup t <$> readIORef (kinds tree) >>= \case
  Just k -> return k
  Nothing -> do
    let k = work_
    modifyIORef' (kinds tree) (M.insert t k)
    return k
  where
    work_
      | Just k <- M.lookup t (handlers tree) = k
      | skipped t = Skip
      | otherwise = case D.tyConName (typeRepTyCon t) of
          "[]" -> List
          "List" -> List
          "Bag" -> Bagged
          "NonEmpty" -> Several
          "GenLocated" -> Located
          "WithHsDocIdentifiers" -> First
          _ -> Plain

-- | Constructors that only lead to something else.
transparent :: S.Set String
transparent = S.fromList
  [ "XExpr", "WrapExpr", "ExpansionExpr", "XCmd", "XPat", "XHsBindsLR", "XValBindsLR", "XSig", "HsIPName", "FieldLabelString", "HsConPatTyArg"
  , "WarningCategory" ]

tree_ :: forall a. Data a => Tree -> a -> IO ()
tree_ tree x = kindOf tree (typeOf x) >>= \case
  Skip -> w e "_"
  Own f -> maybe (return ()) f (cast x)
  List -> fromMaybe plain (inside items x)
  Bagged -> mconcat (gmapQ go x)
  Several -> fromMaybe plain (inside several x)
  Located -> case gmapQ Any_ x of
    [Any_ l, Any_ a] -> do
      out_ <- return (out e)
      let s = spanOf l
      unless (isNothing s || s == Just noSrcSpan) $ w e "L" >> mapM_ (place out_) s
      go a
    _ -> plain
  First -> sequence_ (take 1 (gmapQ go x))
  Plain -> plain
  where
    e = env tree
    go :: forall b. Data b => b -> IO ()
    go = tree_ tree
    plain
      | c `S.member` transparent = sequence_ (gmapQ unlessSkipped x)
      | otherwise = w e (fromString c) >> sequence_ (gmapQ go x)
    c = showConstr (toConstr x)
    unlessSkipped :: forall b. Data b => b -> IO ()
    unlessSkipped y = kindOf tree (typeOf y) >>= \case Skip -> return (); _ -> go y
    items :: forall b. Data b => [b] -> IO ()
    items = each e go
    several :: forall b. Data b => NE.NonEmpty b -> IO ()
    several = each e go . NE.toList

data Any_ = forall b. Data b => Any_ b

spanOf :: Data l => l -> Maybe SrcSpan
spanOf l = case cast l of
  Just s -> Just s
  Nothing -> listToMaybe (catMaybes (gmapQ cast l))

-- | Applies a function on containers to a container.
inside :: forall t a q. (Typeable t, Data a) => (forall b. Data b => t b -> q) -> a -> Maybe q
inside f x = (\(On g) -> g x) <$> dataCast1 (On f)

newtype On q a = On (a -> q)

handlers :: Tree -> M.Map TypeRep Kind
handlers tree = M.fromList
  [ own (\(n :: Name) -> w e "n" >> nameOf e n)
  , own (\(v :: Id) -> w e "v" >> var e v)
  , own rdr
  , own (\case RealDataCon c -> w e "c" >> datacon e c; PatSynCon p -> synFuns p >> w e "p" >> patsyn e p)
  , own (\(c :: DataCon) -> w e "c" >> datacon e c)
  , own (tycon e)
  , own (\(t :: Type) -> ty e t)
  , own (\(c :: Coercion) -> co e c)
  , own (\(x :: CoreExpr) -> expr e x)
  , own (b_ e)
  , own (n_ e)
  , own (n_ e . (fromEnum :: Char -> Int))
  , own (big e)
  , own (str e)
  , own (\case NoSourceText -> n_ e 0; SourceText s -> str e s)
  , own (\(b :: B.ByteString) -> bytes (out e) b)
  , own (\(m :: ModuleName) -> str e (moduleNameFS m))
  , own (\(u :: UnitId) -> str e (unitIdFS u))
  , own (\(m :: Module) -> module_ (out e) m)
  , own (w e . maybe "Nothing" (\b -> if b then "JustTrue" else "JustFalse") :: Maybe Bool -> IO ())
  , own (\(s :: NameSet) -> w e "Names" >> each e (nameOf e) (nameSetElemsStable s))
  , own (\(s :: UniqSet ConLikeName) -> each e (tree_ tree) (nonDetEltsUniqSet s))
  , own (\(g :: FieldGlobalRdrElt) -> named (greName g) >> case greParent g of ParentIs p -> named p; NoParent -> w e "Nothing")
  -- Whether a literal pattern has a minus (`NPat`): in the parsed tree the operator says nothing else.
  , own (\(m :: Maybe NoExtField) -> w e (maybe "_" (const "SyntaxExprRn _") m))
  , own (\(HER r t _) -> w e "HER" >> readIORef r >>= tree_ tree >> ty e t >> w e "_")
  , own evBinds
  , own (\t -> case t of EvTypeableTyCon c _ -> repName c >> typeable t; _ -> typeable t)
  , own (pragma e)
  , own (\(t :: [CoreTickish]) -> case t of
      [ProfNote (NormalCC f n m _) True True] -> w e "Prof" >> str e n >> module_ (out e) m >> n_ e (maybe 0 unCostCentreIndex (gmapQi 1 cast f))
      _ -> w e "Nothing")
  , own (activation e)
  , own (\(CType s h (t, n)) -> do
      maybe (n_ e 0) header h >> str e n
      source e s >> maybe (n_ e 0) (\(Header x _) -> source e x) h >> source e t)
  , own header
  , own (\case NoIEWildcard -> n_ e 0; IEWildcard n -> n_ e (n + 1))
  , own (\(_ :: LHsSigType GhcTc) -> w e "_")  -- `undefined`: that of a foreign declaration, once typechecked.
  ]
  where
    e = env tree
    own :: forall b. Typeable b => (b -> IO ()) -> (TypeRep, Kind)
    own f = (typeRep (Proxy :: Proxy b), Own f)
    named n = w e "n" >> nameOf e n
    header (Header _ h) = str e h
    occ o = w e (space o) >> str e (occNameMangledFS o)
    rdr = \case
      Unqual o -> w e "Unqual" >> occ o
      Qual m o -> w e "Qual" >> str e (moduleNameFS m) >> occ o
      Orig m o -> w e "Orig" >> module_ (out e) m >> occ o
      Exact n -> w e "Exact" >> named n
    evBinds = \case
      EvBinds b -> w e "EvBinds" >> each e bind_ (bagToList b)
      TcEvBinds (EvBindsVar u r _) | live e -> do
        w e "TcEvBinds" >> unique (out e) u
        readIORef r >>= each e bind_ . bagToList . evBindMapBinds
      TcEvBinds _ -> w e "EvBinds" >> n_ e 0  -- in the body of a typed quotation, which nobody looks at again and GHC doesn't zonk
    bind_ (EvBind v t i) = do
      w e "EvBind" >> var' v >> tree_ tree t
      case i of
        EvBindGiven -> w e "EvBindGiven"
        EvBindWanted c -> w e "EvBindWanted" >> b_ e c
    var' v = w e "v" >> var e v
    repName c = forM_ (tyConRepName_maybe c) $ \n -> modifyIORef' (extra tree) (n :)
    synFuns p = modifyIORef' (extra tree) ([ n | (n, _, _) <- patSynMatcher p : maybeToList (patSynBuilder p) ] ++)
    typeable :: EvTypeable -> IO ()
    typeable t = w e (fromString (showConstr (toConstr t))) >> sequence_ (gmapQ (tree_ tree) t)

-- ---- Files ----

save :: Tree -> FilePath -> String -> IO ()
save tree path stage = wiredIn (env tree) >> fronts (env tree) >>= finish (out (env tree)) path stage

title :: Tree -> Module -> IO ()
title tree m = w (env tree) "module" >> module_ (out (env tree)) m

-- | Stage `ps`: a file as parsed.
writeParsed :: FilePath -> Module -> Located (HsModule GhcPs) -> IO ()
writeParsed path m x = do
  tree <- newTree
  title tree m
  w (env tree) "\nparsed" >> tree_ tree x
  save tree path "ps"

-- | What the renamer made.
data Renamed = Renamed
  { groups :: [HsGroup GhcRn]  -- ^ One for each stretch between two declaration splices.
  , imports :: [LImportDecl GhcRn]
  , fixities :: [(Unique, FixItem)]
  }

-- | Stage `rn`: declarations as renamed.
writeRenamed :: FilePath -> Module -> Renamed -> IO ()
writeRenamed path m r = do
  tree <- newTree
  let e = env tree
  title tree m
  w e "\nimports" >> tree_ tree (imports r)
  w e "\nfixities" >> each e (\(u, FixItem o f) -> unique (out e) u >> str e (occNameMangledFS o) >> tree_ tree f) (fixities r)
  w e "\ngroups" >> each e (\g -> line (out e) >> tree_ tree g) (groups r)
  save tree path "rn"

-- | What the type checker made, for the desugarer.
data Typechecked = Typechecked
  { counter :: Word64  -- ^ The unique number that GHC hands out next.
  , look :: Name -> IO (Maybe TyThing)
  , evidence :: Bag EvBind
  , binds :: LHsBinds GhcTc
  , rules :: [LRuleDecl GhcTc]
  , foreigns :: [LForeignDecl GhcTc]
  , specs :: [LTcSpecPrag]
  , keep, exports :: NameSet
  , tcs :: [TyCon]
  , insts :: [ClsInst]
  , famInsts :: [FamInst]
  , patSyns :: [PatSyn]
  , matches :: [CompleteMatch]
  , checker :: Checker
  }

-- | What the pattern-match checker goes by: which of its warnings are on, `-fmax-pmcheck-models` and `-fmax-uncovered-patterns`, and all
-- `COMPLETE` pragmas that it sees.
data Checker = Checker { warned :: [String], limits :: [Int], visible :: [CompleteMatch] }

-- | Stage `tc`: bindings as typechecked, and the things that the desugarer looks up by their names, if they are loaded.
writeTypechecked :: FilePath -> Module -> Typechecked -> IO ()
writeTypechecked path m t = do
  tree <- newTree
  let e = env tree
      section :: Data a => a -> IO ()
      section = tree_ tree
  -- Before what other modules know about them from an hs-boot file.
  mapM_ (near e . ATyCon) (tcs t)
  title tree m
  w e "\ncounter" >> word (out e) (counter t)
  w e "\nevidence" >> section (EvBinds (evidence t))
  w e "\nbinds" >> section (binds t)
  w e "\nrules" >> section (rules t)
  w e "\nforeign" >> section (foreigns t)
  w e "\nspecs" >> section (specs t)
  w e "\nkeep" >> section (keep t)
  w e "\nexports" >> section (exports t)
  w e "\ntycons" >> each e (tycon e) (tcs t)
  w e "\ninsts" >> each e (instance_ e) (insts t)
  w e "\nfaminsts" >> each e (famInstance e) (famInsts t)
  w e "\npatsyns" >> each e (patsyn e) (patSyns t)
  w e "\ncomplete" >> each e (complete e) (matches t)
  more <- readIORef (extra tree)
  things <- catMaybes <$> mapM (\n -> maybe (look t n) (return . Just) (wiredInNameTyThing_maybe n)) (nameSetElemsStable (mkNameSet (wellKnown ++ more)))
  w e "\nthings" >> each e (thing e) things
  -- Quotations need the name even if nothing has read its interface.
  w e "\nknown" >> each e (nameOf e) [negateName]
  w e "\nchecker" >> each e (w e . fromString) (warned (checker t)) >> mapM_ (int (out e)) (limits (checker t))
  w e "\nvisible" >> each e (complete e) (visible (checker t))
  save tree path "tc"
  where
    complete e (CompleteMatch cs tc) = do
      each e (\case RealDataCon c -> w e "c" >> datacon e c; PatSynCon p -> w e "p" >> patsyn e p) (uniqDSetToList cs)
      maybe (n_ e 0) (tycon e) tc

-- | Names that the desugarer may look up, apart from those of tuples and sums.
wellKnown :: [Name]
wellKnown = map idName wiredInIds ++ concatMap ofTyCon (word8TyCon : primTyCons ++ wiredInTyCons) ++ basicKnownKeyNames ++ templateHaskellNames
  where ofTyCon t = tyConName t : map dataConName (tyConDataCons t)
