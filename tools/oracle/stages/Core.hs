{-# LANGUAGE ExistentialQuantification #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE OverloadedStrings #-}
-- | Core programs as text, with all that they refer to: types, coercions, variables, type constructors, data constructors,
-- classes, pattern synonyms, axioms and instances. `fhc.exact.core.Dump` reads it into a `Store`; the fields come in
-- the order of the Blood declarations in `src/exact/core`.
--
-- A declaration is written in full if it is at most `reach` steps (5) from the program. One further away has only its name and kind,
-- as if nothing had looked at it yet.
module Core
  ( writeGuts, writePass, writeCgGuts, prepKnows, writeBuiltin
  , Env (out, reach, live, home), newEnv, metas, holes, settle, fronts, wiredIn, ty, co, var, tycon, datacon, class_, patsyn, axiom, expr, instance_, famInstance, thing, near, avail, fixity
  , pragma, source, activation, big, str, nameOf, b_, w, n_, each
  ) where

import Control.Exception (SomeException, evaluate, try)
import Control.Monad
import Data.Data (cast, gmapQi)
import qualified Data.ByteString as B
import qualified Data.ByteString.Builder as BB
import qualified Data.ByteString.Lazy as BL
import Data.Bits (complement, shiftR, (.&.))
import Data.IORef
import qualified Data.IntMap.Strict as IM
import Data.List (elemIndex, findIndex, nub)
import qualified Data.Map.Strict as M
import Data.Maybe
import Data.Ratio (denominator, numerator)
import Data.Word
import System.Mem.StableName

import GHC.Builtin.PrimOps (PrimOp (..), allThePrimOps, primOpFixity, primOpTag, primOpWrapperId)
import GHC.Builtin.PrimOps.Ids (allThePrimOpIds, primOpId)
import GHC.Builtin.Types
import GHC.Builtin.Names (gHC_PRIM)
import GHC.Builtin.Utils (ghcPrimExports, knownKeyNames)
import GHC.Builtin.Types.Literals (typeNatTyCons)
import GHC.Builtin.Types.Prim
import GHC.Core
import GHC.Core.Class
import GHC.Core.ConLike (ConLike (..))
import GHC.Core.Coercion.Axiom
import GHC.Core.DataCon
import GHC.Core.FamInstEnv
import GHC.Core.Opt.Monad (FloatOutSwitches (..))
import GHC.Core.Opt.Pipeline.Types (CoreToDo (..))
import GHC.Core.Opt.Simplify (SimplifyOpts (..))
import GHC.Core.Opt.Simplify.Env (FloatEnable (..), SimplMode (..))
import GHC.Core.InstEnv
import GHC.Core.PatSyn
import GHC.Core.RoughMap (RoughMatchTc (..))
import GHC.Core.TyCo.Rep
import GHC.Core.TyCon
import GHC.Core.Type (coreView, dropForAlls, tyConAppTyCon, tyConAppTyCon_maybe)
import qualified GHC.Data.BooleanFormula as F
import GHC.Data.FastString
import GHC.Driver.DynFlags (DynFlags (..), gopt, xopt)
import GHC.Driver.Flags (GeneralFlag (..))
import GHC.LanguageExtensions (Extension (LinearTypes, RebindableSyntax, StarIsType, StaticPointers, Strict))
import GHC.Runtime.Heap.Layout (ArgDescr (..))
import GHC.Stg.InferTags.TagSig (TagSig (..))
import GHC.StgToCmm.Types (LambdaFormInfo (..), StandardFormInfo (..))
import GHC.Types.Basic
import GHC.Types.Cpr (topCprSig)
import GHC.Types.Demand (isNopSig, isTopDmd)
import GHC.Types.FieldLabel
import GHC.Types.ForeignCall
import GHC.Types.ForeignStubs
import GHC.Types.Avail
import GHC.Types.Fixity
import GHC.Types.Id
import GHC.Types.Id.Info
import GHC.Types.Id.Make (realWorldPrimId, seqId, wiredInIds)
import GHC.Types.Literal
import GHC.Types.Name hiding (varName)
import GHC.Types.SourceText
import GHC.Types.SrcLoc
import GHC.Types.CostCentre
import GHC.Types.CostCentre.State (unCostCentreIndex)
import GHC.Types.Tickish
import GHC.Types.TyThing (TyThing (..), implicitTyConThings, implicitTyThings)
import GHC.Types.Unique
import GHC.Types.Var
import GHC.Tc.Utils.TcType (MetaDetails (..), MetaInfo (..), TcLevel (..), TcTyVarDetails (..), isMetaTyVar)
import GHC.Unit.Module
import GHC.Unit.Module.Deps (dep_orphs)
import GHC.Unit.Module.ModGuts

import Language.Haskell.Syntax.Basic (FieldLabelString (..))
import GHC.Utils.Binary
import GHC.Utils.Outputable (pprCode, showSDocUnsafe)

import Out
import Stg (tagInfo)

-- ---- The tables ----

data Env = Env
  { out :: Out
  , reach :: !Int  -- ^ How far from the program declarations are written in full.
  , level :: !Int
  , apart :: !Bool
    -- ^ Whether a type as an hs-boot file has it, without constructors, is something else than the type itself; also a synonym of it.
  , live :: !Bool
    -- ^ Whether the module is still being type checked: then a local variable is known by its unique, and the type checker's own variables and holes are
    -- written with their levels and with the values they have when they are first written.
  , home :: !(Maybe Module)  -- ^ A module whose declarations are always written in full.
  , local :: !Int  -- ^ With `home`: how far from the program variables with local names are written in full.
  , types, coercions :: Shared
  , tycons, datacons, classes, patsyns, axioms, vars :: Rows
  , varIds :: IORef (IM.IntMap [(StableName Var, Int)])
  , work :: IORef [IO ()]
  , openMetas :: IORef (M.Map Int TcTyVar)  -- ^ Unification variables without a value, by their numbers. For `live`.
  , openHoles :: IORef (M.Map Word64 (CoercionHole, Int))  -- ^ Holes, and the numbers of the coercions that they are. For `live`.
  , families :: IORef [TyCon]  -- ^ The open type and data families that were written in full, for `instancesOf`.
  }

-- | Nodes that are the same if their text is the same. Each heap object is looked at once.
data Shared = Shared (IORef (M.Map B.ByteString Int)) (IORef BB.Builder) (IORef (IM.IntMap [(Place, Int)]))

data Place = forall a. Place (StableName a)

-- | Things that may refer to one another in circles: they get their number first and their text later. Also kept: how far each is from the
-- program.
data Rows = Rows (IORef (M.Map Word64 (Int, Int))) (IORef (IM.IntMap BB.Builder))

newEnv :: Out -> IO Env
newEnv o = Env o 5 0 False False Nothing 0 <$> shared <*> shared <*> rows <*> rows <*> rows <*> rows <*> rows <*> rows <*> newIORef IM.empty <*> newIORef []
  <*> newIORef M.empty <*> newIORef M.empty <*> newIORef []
  where
    shared = Shared <$> newIORef M.empty <*> newIORef mempty <*> newIORef IM.empty
    rows = Rows <$> newIORef M.empty <*> newIORef IM.empty

-- | The unification variables and the holes without a value that were written so far, with their numbers.
metas :: Env -> IO [(Int, TcTyVar)]
metas e = M.toList <$> readIORef (openMetas e)

holes :: Env -> IO [(Int, CoercionHole)]
holes e = readIORef (openHoles e) >>= filterM (fmap isNothing . readIORef . ch_ref . snd) . map (\(h, i) -> (i, h)) . M.elems

-- | Whether a declaration is so far from the program that only its name and its kind are written.
far_ :: Env -> Int -> Name -> Bool
far_ e more n = case (home e, nameModule_maybe n) of
  (Nothing, _) -> level e > reach e + more
  (_, Nothing) -> level e > max (local e) (reach e) + more
  (h, m) -> level e > reach e + more && h /= m

-- | The number of a node, whose text `write` makes.
node :: Env -> Shared -> a -> (Env -> IO ()) -> IO Int
node e (Shared ids text seen) x write = do
  n <- makeStableName x
  let key = hashStableName n
  known <- IM.findWithDefault [] key <$> readIORef seen
  case [i | (Place m, i) <- known, eqStableName m n] of
    i : _ -> return i
    [] -> do
      t <- capture (out e) (\o -> write e { out = o })
      let bytes_ = BL.toStrict (BB.toLazyByteString t)
      old <- M.lookup bytes_ <$> readIORef ids
      i <- case old of
        Just i -> return i
        Nothing -> do
          i <- (+ 1) . M.size <$> readIORef ids
          modifyIORef' ids (M.insert bytes_ i)
          modifyIORef' text (<> BB.byteString bytes_ <> "\n")
          return i
      modifyIORef' seen (IM.insertWith (++) key [(Place n, i)])
      return i

row :: Env -> Rows -> Word64 -> (Env -> IO ()) -> IO Int
row e (Rows ids text) key write = readIORef ids >>= \m -> case M.lookup key m of
  Just (i, l) | l <= level e -> return i
              | otherwise -> put i m  -- Written again, as this way to it is shorter.
  Nothing -> put (M.size m + 1) m
  where put i m = writeIORef ids (M.insert key (i, level e) m) >> later e text i write >> return i

later :: Env -> IORef (IM.IntMap BB.Builder) -> Int -> (Env -> IO ()) -> IO ()
later e text i write = modifyIORef' (work e) (job :)
  where
    job = capture (out e) (\o -> write e { out = o, level = level e + 1 }) >>= modifyIORef' text . IM.insert i . oneLine
    -- Expressions in unfoldings have several, and a reader wants to go past an entry.
    oneLine = BB.lazyByteString . BL.map (\c -> if c == 10 then 32 else c) . BB.toLazyByteString

-- | Writes the declarations that others asked for, in the order in which they were asked for.
settle :: Env -> IO ()
settle e = do
  jobs <- readIORef (work e)
  writeIORef (work e) []
  unless (null jobs) $ sequence_ (reverse jobs) >> settle e

-- | The instances of the families that were written, from other modules than the one of `own`, and those of the families that these mention. Families
-- with many instances are left out: the passes on Core only ask at the top of the type of a case's binder.
instancesOf :: Env -> FamInstEnvs -> [FamInst] -> IO [FamInst]
instancesOf e envs own = go []
  where
    go done = settle e >> readIORef (families e) >>= \fs -> writeIORef (families e) [] >> case [ f | f <- nub fs, f `notElem` done ] of
      [] -> return []
      new -> do
        let found = [ i | f <- new, let is = familyInstances envs f, null (drop 40 is), i <- is, axiomName i `notElem` map axiomName own ]
        _ <- capture (out e) $ \o -> mapM_ (famInstance e { out = o }) found
        (found ++) <$> go (new ++ done)
    axiomName = coAxiomName . fi_axiom

fronts :: Env -> IO [Front]
fronts e = do
  settle e
  sequence
    [ rows "tycons" (tycons e), rows "datacons" (datacons e), rows "classes" (classes e), rows "patsyns" (patsyns e)
    , rows "axioms" (axioms e), rows "vars" (vars e), nodes "types" (types e), nodes "coercions" (coercions e) ]
  where
    rows t (Rows ids text) = Front t . M.size <$> readIORef ids <*> (foldMap (<> "\n") . IM.elems <$> readIORef text)
    nodes t (Shared ids text _) = Front t . M.size <$> readIORef ids <*> readIORef text

w :: Env -> BB.Builder -> IO ()
w e = con (out e)

n_ :: Env -> Int -> IO ()
n_ e = int (out e)

b_ :: Env -> Bool -> IO ()
b_ e = bool (out e)

each :: Env -> (a -> IO ()) -> [a] -> IO ()
each e = list (out e)

str :: Env -> FastString -> IO ()
str e = faststr (out e)

nameOf :: Env -> Name -> IO ()
nameOf e = name (out e)

orNone :: Env -> (a -> IO ()) -> Maybe a -> IO ()
orNone e = maybe (n_ e 0)

-- | A number of any size: 1 if it is negative, then its 64-bit limbs, the lowest first.
big :: Env -> Integer -> IO ()
big e x = b_ e (x < 0) >> each e (word (out e)) (limbs (abs x))
  where
    limbs 0 = []
    limbs v = fromInteger (v .&. 0xffffffffffffffff) : limbs (v `shiftR` 64)

-- | A string of its own table: a value as GHC writes it to interface files.
binary :: Binary a => Env -> a -> IO ()
binary e x = do
  h <- openBinMem 256
  put_ h x
  withBinBuffer h (bytes (out e))

-- | The type constructors that functions on types know by name. Every dump has them, so that its reader can find them.
wiredIn :: Env -> IO ()
wiredIn e = void $ capture (out e) $ \o -> mapM_ (tycon e { out = o })
  [ tYPETyCon, cONSTRAINTTyCon, fUNTyCon, ctArrowTyCon, ccArrowTyCon, tcArrowTyCon, eqPrimTyCon, eqReprPrimTyCon, eqPhantPrimTyCon
  , eqTyCon, heqTyCon, coercibleTyCon, multiplicityTyCon, oneDataConTyCon, manyDataConTyCon, multMulTyCon, unrestrictedFunTyCon
  , constraintKindTyCon, liftedTypeKindTyCon, unliftedTypeKindTyCon, tyConAppTyCon zeroBitTypeKind, levityTyCon, liftedDataConTyCon
  , unliftedDataConTyCon, runtimeRepTyCon, boxedRepDataConTyCon, tupleRepDataConTyCon, sumRepDataConTyCon, liftedRepTyCon
  , unliftedRepTyCon, tyConAppTyCon zeroBitRepTy, naturalTyCon, typeSymbolKindCon, charTyCon
  , addrPrimTyCon, byteArrayPrimTyCon, charPrimTyCon, floatPrimTyCon, doublePrimTyCon
  , intPrimTyCon, int8PrimTyCon, int16PrimTyCon, int32PrimTyCon, int64PrimTyCon
  , wordPrimTyCon, word8PrimTyCon, word16PrimTyCon, word32PrimTyCon, word64PrimTyCon ]

-- | What the simplifier may add to a program that didn't mention it: the results of its built-in rules, calls of `impossibleError`, and `Any` for
-- a type variable that a rule of the program leaves open.
forSimplifier :: Env -> IO ()
forSimplifier e = mapM_ (near e)
  (map AnId wiredInIds ++ map (AnId . primOpId) ops ++ map ATyCon
    [ anyTyCon, statePrimTyCon, realWorldTyCon, boolTyCon, orderingTyCon, integerTyCon, naturalTyCon, floatTyCon, doubleTyCon
    , tupleTyCon Unboxed 0, tupleTyCon Unboxed 2, tupleTyCon Unboxed 3, sumTyCon 2 ])
  where
    ops = [ IntSraOp, IntSrlOp, IntAndOp, IntSubOp, WordAndOp, FloatNegOp, FloatAddOp, FloatSubOp, FloatMulOp, DoubleNegOp, DoubleAddOp, DoubleSubOp
          , DoubleMulOp, IntToInt8Op, IntToInt16Op, IntToInt32Op, WordToWord8Op, WordToWord16Op, WordToWord32Op, Narrow8IntOp, Narrow16IntOp
          , Narrow32IntOp, Narrow8WordOp, Narrow16WordOp, Narrow32WordOp, IntQuotOp, IntRemOp, Int8QuotOp, Int8RemOp, Int16QuotOp, Int16RemOp
          , Int32QuotOp, Int32RemOp, WordQuotOp, WordRemOp, Word8QuotOp, Word8RemOp, Word16QuotOp, Word16RemOp, Word32QuotOp, Word32RemOp ]

-- ---- Types and coercions ----

ty :: Env -> Type -> IO ()
ty e t0 = do
  t <- evaluate t0
  i <- node e (types e) t $ \e' -> case t of
    TyVarTy v -> w e' "Var" >> var e' v
    AppTy f a -> w e' "App" >> ty e' f >> ty e' a
    TyConApp tc ts -> w e' "ConApp" >> tycon e' tc >> each e' (ty e') ts
    ForAllTy (Bndr v fl) b -> w e' "ForAll" >> var e' v >> w e' (flag fl) >> ty e' b
    FunTy af m a r -> w e' "Fun" >> w e' (funFlag af) >> ty e' m >> ty e' a >> ty e' r
    LitTy (NumTyLit x) -> w e' "Num" >> big e' x
    LitTy (StrTyLit s) -> w e' "Str" >> str e' s
    LitTy (CharTyLit c) -> w e' "Char" >> n_ e' (fromEnum c)
    CastTy a c -> w e' "Cast" >> ty e' a >> co e' c
    CoercionTy c -> w e' "Coercion" >> co e' c
  n_ e i

flag :: ForAllTyFlag -> BB.Builder
flag = \case
  Inferred -> "Inferred"
  Specified -> "Specified"
  Required -> "Required"

funFlag :: FunTyFlag -> BB.Builder
funFlag = \case
  FTF_T_T -> "TT"
  FTF_T_C -> "TC"
  FTF_C_T -> "CT"
  FTF_C_C -> "CC"

role :: Role -> BB.Builder
role = \case
  Nominal -> "Nominal"
  Representational -> "Representational"
  Phantom -> "Phantom"

co :: Env -> Coercion -> IO ()
co e c0 = evaluate c0 >>= \case
  HoleCo h | live e -> do
    -- Its text changes when it gets a value, so it is known by its unique.
    let key = getKey (varUnique (coHoleCoVar h))
    M.lookup key <$> readIORef (openHoles e) >>= \case
      Just (_, i) -> n_ e i
      Nothing -> do
        i <- coNode e (HoleCo h)
        modifyIORef' (openHoles e) (M.insert key (h, i))
        n_ e i
  c -> coNode e c >>= n_ e

coNode :: Env -> Coercion -> IO Int
coNode e c = do
  i <- node e (coercions e) c $ \e' ->
    let r x = w e' (role x)
        go = co e'
    in case c of
      Refl t -> w e' "Refl" >> ty e' t
      GRefl x t m -> w e' "GRefl" >> r x >> ty e' t >> (case m of MRefl -> n_ e' 0; MCo k -> go k)
      TyConAppCo x tc cs -> w e' "TyConApp" >> r x >> tycon e' tc >> each e' go cs
      AppCo f a -> w e' "App" >> go f >> go a
      ForAllCo v k b -> w e' "ForAll" >> var e' v >> go k >> go b
      FunCo x l ri m a b -> w e' "Fun" >> r x >> w e' (funFlag l) >> w e' (funFlag ri) >> go m >> go a >> go b
      CoVarCo v -> w e' "Var" >> var e' v
      AxiomInstCo ax br cs -> w e' "AxiomInst" >> axiom e' ax >> n_ e' br >> each e' go cs
      AxiomRuleCo ru cs -> w e' "AxiomRule" >> str e' (coaxrName ru) >> each e' go cs
      UnivCo p x a b -> w e' "Univ" >> prov e' p >> r x >> ty e' a >> ty e' b
      SymCo a -> w e' "Sym" >> go a
      TransCo a b -> w e' "Trans" >> go a >> go b
      SelCo s a -> w e' "Sel" >> sel e' s >> go a
      LRCo CLeft a -> w e' "LR" >> b_ e' True >> go a
      LRCo CRight a -> w e' "LR" >> b_ e' False >> go a
      InstCo a b -> w e' "Inst" >> go a >> go b
      KindCo a -> w e' "Kind" >> go a
      SubCo a -> w e' "Sub" >> go a
      HoleCo h | live e' -> do
        w e' "Open" >> var e' (coHoleCoVar h)
        readIORef (ch_ref h) >>= orNone e' go
        b_ e' (ch_hetero_kind h)
      HoleCo h -> w e' "Hole" >> var e' (coHoleCoVar h)
  return i
  where
    prov e' = \case
      PhantomProv k -> w e' "Phantom" >> co e' k
      ProofIrrelProv k -> w e' "ProofIrrel" >> co e' k
      PluginProv s -> w e' "Plugin" >> str e' (fsLit s)
      CorePrepProv homo -> w e' "CorePrep" >> b_ e' homo
    sel e' = \case
      SelTyCon i r -> w e' "TyCon" >> n_ e' i >> w e' (role r)
      SelFun SelMult -> w e' "FunMult"
      SelFun SelArg -> w e' "FunArg"
      SelFun SelRes -> w e' "FunRes"
      SelForAll -> w e' "ForAll"

-- ---- Variables ----

-- | Versions of a variable are told apart by where they are in memory.
var :: Env -> Var -> IO ()
var e v0 = do
  v <- evaluate v0
  -- A unification variable is one thing with a value. A skolem isn't: instantiating a type leaves the variables that it binds their numbers, and
  -- gives them other kinds. Variables of `mkTemplateLocals` have numbers of their own that are used again and again.
  if live e && (isMetaTyVar v || isLocalId v && fst (unpkUnique (varUnique v)) /= 'B') then known_ v else anywhere v
  where
    anywhere v = do
      n <- makeStableName v
      known <- IM.findWithDefault [] (hashStableName n) <$> readIORef (varIds e)
      case [i | (m, i) <- known, m == n] of
        i : _ -> n_ e i
        [] -> do
          let Rows ids text = vars e
          i <- (+ 1) . M.size <$> readIORef ids
          modifyIORef' ids (M.insert (fromIntegral i) (i, level e))
          modifyIORef' (varIds e) (IM.insertWith (++) (hashStableName n) [(n, i)])
          later e text i (`varRow` v)
          n_ e i
    known_ v = do
      let Rows ids text = vars e
          key = getKey (varUnique v)
      M.lookup key <$> readIORef ids >>= \case
        Just (i, _) -> n_ e i
        Nothing -> do
          i <- (+ 1) . M.size <$> readIORef ids
          modifyIORef' ids (M.insert key (i, level e))
          later e text i $ \e' -> varRow e' v >> open i v
          n_ e i
    open i v = when (isTcTyVar v) $ case tcTyVarDetails v of
      MetaTv { mtv_ref = r } -> readIORef r >>= \case
        Flexi -> modifyIORef' (openMetas e) (M.insert i v)
        Indirect _ -> return ()
      _ -> return ()

varRow :: Env -> Var -> IO ()
varRow e v = do
  nameOf e (varName v)
  ty e (varType v)
  if isTyVar v then n_ e 0 >> (if live e && isTcTyVar v then details' (tcTyVarDetails v) else w e "TyVar") else do
    orNone e (ty e) (varMultMaybe v)
    w e "Id"
    w e (if isGlobalId v then "Global" else if isExportedId v then "Exported" else "NotExported")
    let far = far_ e 0 (varName v)
    if far && not (isCoVar v) then w e "Vanilla" else details (idDetails v)
    info e far (idInfo v)
  where
    details' = \case
      SkolemTv _ (TcLevel l) o -> w e "Skolem" >> n_ e l >> b_ e o
      RuntimeUnk -> w e "RuntimeUnk"
      MetaTv i r (TcLevel l) -> do
        w e "Meta"
        w e (case i of TauTv -> "Tau"; TyVarTv -> "TyVarTv"; RuntimeUnkTv -> "RuntimeUnk"; CycleBreakerTv -> "CycleBreaker"; ConcreteTv _ -> "Concrete")
        n_ e l
        readIORef r >>= \case
          Flexi -> n_ e 0
          Indirect t -> ty e t
    details = \case
      VanillaId -> w e "Vanilla"
      RecSelId p f naughty -> do
        w e "RecSel"
        case p of
          RecSelData tc -> tycon e tc >> b_ e False
          RecSelPatSyn ps -> patsyn e ps >> b_ e True
        field e f
        b_ e naughty
      DataConWorkId c -> w e "DataConWork" >> datacon e c
      DataConWrapId c -> w e "DataConWrap" >> datacon e c
      ClassOpId c t -> w e "ClassOp" >> class_ e c >> b_ e t
      PrimOpId p r -> w e "PrimOp" >> n_ e (primOpTag p) >> b_ e r
      FCallId (CCall (CCallSpec t c s)) -> do
        w e "FCall"
        w e (case c of CCallConv -> "CCall"; CApiConv -> "CApi"; StdCallConv -> "StdCall"; PrimCallConv -> "Prim"; JavaScriptCallConv -> "JavaScript")
        w e (case s of PlaySafe -> "Safe"; PlayInterruptible -> "Interruptible"; PlayRisky -> "Unsafe")
        case t of
          StaticTarget text l u f -> w e "Static" >> str e l >> orNone e (str e . unitFS) u >> b_ e f >> source e text
          DynamicTarget -> w e "Dynamic"
      TickBoxOpId (TickBox m i) -> w e "TickBoxOp" >> module_ (out e) m >> n_ e i
      DFunId nt -> w e "DFun" >> b_ e nt
      CoVarId -> w e "CoVar"
      JoinId n ms -> w e "Join" >> n_ e n >> b_ e (isJust ms) >> marks (fromMaybe [] ms)
      WorkerLikeId ms -> w e "WorkerLike" >> marks ms
    marks = each e (b_ e . isMarkedCbv)

info :: Env -> Bool -> IdInfo -> IO ()
info e far i = do
  n_ e (arityInfo i)
  b_ e (mayHaveCafRefs (cafInfo i))
  b_ e (case oneShotInfo i of OneShotLam -> True; NoOneShotInfo -> False)
  if far then w e "None" >> n_ e 0 else do
    unfolding (realUnfoldingInfo i)
    each e (rule e) (ruleInfoRules (ruleInfo i))
  pragma e (inlinePragInfo i)
  occ (occInfo i)
  if isNopSig (dmdSigInfo i) then n_ e 0 else binary e (dmdSigInfo i)
  if cprSigInfo i == topCprSig then n_ e 0 else binary e (cprSigInfo i)
  if isTopDmd (demandInfo i) then n_ e 0 else binary e (demandInfo i)
  -- GHC works it out when somebody looks, which fails for unboxed tuples' constructors: nobody may look at theirs.
  known <- maybe (return Nothing) (\x -> either nothing Just <$> try (evaluate x)) (lfInfo i)
  maybe (w e "-") lf known
  maybe (n_ e 0) (\(TagSig t) -> n_ e 1 >> tagInfo (out e) t) (tagSigInfo i)
  where
    nothing :: SomeException -> Maybe a
    nothing _ = Nothing
    unfolding = \case
      NoUnfolding -> w e "None"
      BootUnfolding -> w e "Boot"
      OtherCon cs -> w e "OtherCon" >> each e (altcon e) cs
      DFunUnfolding bs c as -> w e "DFun" >> each e (var e) bs >> datacon e c >> each e (expr e) as
      CoreUnfolding t s top (UnfoldingCache v cl wf x) g -> do
        w e "Core"
        w e (case s of VanillaSrc -> "Vanilla"; StableUserSrc -> "StableUser"; StableSystemSrc -> "StableSystem"; CompulsorySrc -> "Compulsory")
        mapM_ (b_ e) [top, v, cl, wf, x]
        case g of
          UnfWhen a u bo -> w e "When" >> n_ e a >> b_ e u >> b_ e bo
          UnfIfGoodArgs as s' r -> w e "IfGoodArgs" >> each e (n_ e) as >> n_ e s' >> n_ e r
          UnfNever -> w e "Never"
        expr e t
    occ = \case
      ManyOccs t -> w e "Many" >> tail_ t
      IAmDead -> w e "Dead"
      OneOcc l n int_ t -> w e "One" >> b_ e (l == IsInsideLam) >> n_ e n >> b_ e (int_ == IsInteresting) >> tail_ t
      IAmALoopBreaker r t -> w e "LoopBreaker" >> b_ e r >> tail_ t
    tail_ = \case
      AlwaysTailCalled n -> n_ e n >> b_ e True
      NoTailCallInfo -> n_ e 0 >> b_ e False
    lf = \case
      LFReEntrant t a nf d -> w e "ReEntrant" >> b_ e (isTopLevel t) >> n_ e a >> b_ e nf >> descr d
      LFThunk t nf u f m -> w e "Thunk" >> b_ e (isTopLevel t) >> b_ e nf >> b_ e u >> form f >> b_ e m
      LFCon c -> w e "Con" >> datacon e c
      LFUnknown f -> w e "Unknown" >> b_ e f
      LFUnlifted -> w e "Unlifted"
      LFLetNoEscape -> w e "LetNoEscape"
    descr = \case
      ArgSpec n -> w e "Spec" >> n_ e n
      ArgGen bs -> w e "Gen" >> each e (b_ e) bs
      ArgUnknown -> w e "Unknown"
    form = \case
      NonStandardThunk -> w e "NonStandard"
      SelectorThunk n -> w e "Selector" >> n_ e n
      ApThunk n -> w e "Ap" >> n_ e n

pragma :: Env -> InlinePragma -> IO ()
pragma e p
  | p == defaultInlinePragma = w e "-"
  | otherwise = do
      let (s, src) = case inl_inline p of
            Inline t -> ("Inline", t)
            Inlinable t -> ("Inlinable", t)
            NoInline t -> ("NoInline", t)
            Opaque t -> ("Opaque", t)
            NoUserInlinePrag -> ("None", NoSourceText)
      w e s
      n_ e (fromMaybe (-1) (inl_sat p))
      activation e (inl_act p)
      b_ e (isConLike (inl_rule p))
      source e src >> source e (inl_src p)

source :: Env -> SourceText -> IO ()
source e = \case
  NoSourceText -> n_ e 0
  SourceText s -> str e s

activation :: Env -> Activation -> IO ()
activation e = \case
  AlwaysActive -> w e "Always"
  ActiveBefore t n -> w e "BeforePhase" >> n_ e n >> source e t
  ActiveAfter t n -> w e "ActiveAfter" >> n_ e n >> source e t
  FinalActive -> w e "FinalActive"
  NeverActive -> w e "Never"

rule :: Env -> CoreRule -> IO ()
rule e = \case
  BuiltinRule nm fn n _ -> w e "Builtin" >> str e nm >> nameOf e fn >> n_ e n
  Rule nm act fn known bs as rhs auto origin orph local -> do
    w e "Rule"
    str e nm
    activation e act
    nameOf e fn
    each e (orNone e (nameOf e)) known
    each e (var e) bs
    each e (expr e) as
    expr e rhs
    b_ e auto
    module_ (out e) origin
    orphan e orph
    b_ e local

-- | The namespace and the text of the name that something hangs off, or `-` for an orphan.
orphan :: Env -> IsOrphan -> IO ()
orphan e = \case
  IsOrphan -> w e "-"
  NotOrphan o -> do
    w e (if isDataOcc o then "Data" else if isTvOcc o then "TyVar" else if isTcOcc o then "TcCls" else "Var")
    str e (occNameMangledFS o)

-- ---- Expressions ----

expr :: Env -> CoreExpr -> IO ()
expr e x0 = case x0 of
  Var v -> w e "Var" >> var e v
  Lit l -> w e "Lit" >> literal e l
  App f a -> w e "App" >> expr e f >> expr e a
  Lam v b -> w e "Lam" >> var e v >> expr e b
  Let b x -> w e "Let" >> bind e b >> expr e x
  Case s v t as -> new (out e) "Case" >> expr e s >> var e v >> ty e t >> each e alt as
  Cast x c -> w e "Cast" >> expr e x >> co e c
  Tick t x -> case t of
    HpcTick m i -> w e "Tick Hpc" >> module_ (out e) m >> n_ e i >> expr e x
    -- `{-# SCC f #-}` for a function
    ProfNote (NormalCC f name m _) c s -> w e "Tick Prof" >> str e name >> module_ (out e) m >> n_ e (maybe 0 unCostCentreIndex (gmapQi 1 cast f)) >> b_ e c >> b_ e s >> expr e x
    _ -> error "stages: a tick that only -prof, -g and GHCi make"
  Type t -> w e "Type" >> ty e t
  Coercion c -> w e "Coercion" >> co e c
  where alt (Alt c vs r) = line (out e) >> altcon e c >> each e (var e) vs >> expr e r

altcon :: Env -> AltCon -> IO ()
altcon e = \case
  DEFAULT -> w e "Default"
  DataAlt c -> w e "Data" >> datacon e c
  LitAlt l -> w e "Lit" >> literal e l

bind :: Env -> CoreBind -> IO ()
bind e = \case
  NonRec v r -> new (out e) "0 1" >> pair (v, r)
  Rec ps -> new (out e) "1" >> each e pair ps
  where pair (v, r) = var e v >> expr e r

literal :: Env -> Literal -> IO ()
literal e = \case
  LitChar c -> w e "Char" >> n_ e (fromEnum c)
  LitNumber k v -> w e "Number" >> w e (kind k) >> big e v
  LitString s -> w e "String" >> bytes (out e) s
  LitNullAddr -> w e "NullAddr"
  LitRubbish c r -> w e "Rubbish" >> b_ e (c == ConstraintLike) >> ty e r
  LitFloat r -> w e "Float" >> big e (numerator r) >> big e (denominator r)
  LitDouble r -> w e "Double" >> big e (numerator r) >> big e (denominator r)
  LitLabel s n f -> w e "Label" >> str e s >> n_ e (fromMaybe (-1) n) >> b_ e (f == IsFunction)
  where
    kind = \case
      LitNumBigNat -> "BigNat"
      LitNumInt -> "Int"
      LitNumInt8 -> "Int8"
      LitNumInt16 -> "Int16"
      LitNumInt32 -> "Int32"
      LitNumInt64 -> "Int64"
      LitNumWord -> "Word"
      LitNumWord8 -> "Word8"
      LitNumWord16 -> "Word16"
      LitNumWord32 -> "Word32"
      LitNumWord64 -> "Word64"

-- ---- Declarations ----

tycon :: Env -> TyCon -> IO ()
tycon e tc = tyconNear e tc >>= n_ e

tyconNear :: Env -> TyCon -> IO Int
tyconNear e tc = row e (tycons e) (if apart e && hollow tc then complement key else key) (`tyconRow` tc)
  where
    key = getKey (tyConUnique tc)
    hollow c = isAbstractTyCon c || maybe False (any hollow . take 1 . heads . snd) (synTyConDefn_maybe c)

-- | The type constructor of a type, and those that are left as its synonyms are taken away one after the other.
heads :: Type -> [TyCon]
heads t = case dropForAlls t of
  t'@(TyConApp c _) -> c : maybe [] heads (coreView t')
  _ -> []

tyconRow :: Env -> TyCon -> IO ()
tyconRow e tc = do
  nameOf e (tyConName tc)
  each e (\(Bndr v vis) -> var e v >> w e (case vis of NamedTCB f -> flag f; AnonTCB -> "Anon")) (tyConBinders tc)
  ty e (tyConResKind tc)
  ty e (tyConKind tc)
  n_ e (tyConArity tc)
  b_ e (tyConHasClosedResKind tc)
  ty e (mkTyConTy tc)
  each e (w e . role) (tyConRoles tc)
  if far_ e 0 (tyConName tc) then w e "Unloaded" else details
  where
    repName = orNone e (nameOf e) (tyConRepName_maybe tc)
    details
      | Just (_, rhs) <- synTyConDefn_maybe tc = do
          w e "Synonym"
          ty e rhs
          mapM_ (b_ e) [isTauTyCon tc, isFamFreeTyCon tc, isForgetfulSynTyCon tc, isConcreteTyCon tc]
          follow rhs
      | Just fam <- famTyConFlav_maybe tc = do
          w e "Family"
          when (isOpenFamilyTyCon tc) $ modifyIORef' (families e) (tc :)
          orNone e (nameOf e) (tyConFamilyResVar_maybe tc)
          case fam of
            DataFamilyTyCon r -> w e "Data" >> nameOf e r
            OpenSynFamilyTyCon -> w e "OpenSyn"
            ClosedSynFamilyTyCon ax -> w e "ClosedSyn" >> orNone e (axiom e) ax
            AbstractClosedSynFamilyTyCon -> w e "AbstractClosedSyn"
            BuiltInSynFamTyCon {} -> w e "BuiltIn" >> n_ e (fromMaybe (-1) (elemIndex tc typeNatTyCons))
          orNone e (tycon e) (tyConAssoc_maybe tc)
          case tyConInjectivityInfo tc of
            NotInjective -> n_ e 0
            Injective is -> each e (b_ e) is
      | Just c <- isPromotedDataCon_maybe tc = do
          w e "PromotedData"
          datacon e c
          repName
          case tyConPromDataConInfo tc of
            NoPromInfo -> w e "None"
            RuntimeRep _ -> w e "RuntimeRep" >> n_ e (dataConTag c)
            VecCount n -> w e "VecCount" >> n_ e n
            VecElem x -> w e "VecElem" >> n_ e (fromEnum' x)
            Levity l -> w e "Levity" >> b_ e (l == Lifted)
      | isPrimTyCon tc = w e "Prim" >> repName
      | isAlgTyCon tc = do
          w e "Alg"
          case tyConCType_maybe tc of
            Just (CType s h (t, n)) -> do
              maybe (n_ e 0) (\(Header _ f) -> str e f) h >> str e n
              source e s >> maybe (n_ e 0) (\(Header x _) -> source e x) h >> source e t
            Nothing -> mapM_ (n_ e) [0, 0, 0, 0, 0]
          b_ e (isGadtSyntaxTyCon tc)
          each e (ty e) (tyConStupidTheta tc)
          case algTyConRhs tc of
            AbstractTyCon -> w e "Abstract"
            DataTyCon cs _ enum td fixed -> w e "Data" >> each e (datacon e) cs >> mapM_ (b_ e) [enum, td, fixed]
            TupleTyCon c s -> w e "Tuple" >> datacon e c >> w e (case s of BoxedTuple -> "Boxed"; UnboxedTuple -> "Unboxed"; ConstraintTuple -> "Constraint")
            SumTyCon cs _ -> w e "Sum" >> each e (datacon e) cs
            NewTyCon c r (vs, er) ax fixed -> do
              w e "New"
              datacon e c
              ty e r
              each e (var e) vs
              ty e er
              axiom e ax
              b_ e fixed
              follow r
          each e (field e) (tyConFieldLabels tc)
          case () of
            _ | Just c <- tyConClass_maybe tc -> w e "Class" >> class_ e c >> repName
              | Just (fam, ts, ax) <- tyConFamInstSig_maybe tc -> w e "DataFamInst" >> axiom e ax >> tycon e fam >> each e (ty e) ts
              | isUnboxedSumTyCon tc -> w e "UnboxedSum"
              | otherwise -> w e "Vanilla" >> repName
      | otherwise = w e "Unloaded"
    -- `unwrapType` looks through any number of newtypes and synonyms, so what they stand for isn't a step away from the program.
    follow = mapM_ (tyconNear e { level = level e - 1 }) . heads
    fromEnum' x = fromMaybe (-1) (elemIndex x [Int8ElemRep, Int16ElemRep, Int32ElemRep, Int64ElemRep, Word8ElemRep, Word16ElemRep, Word32ElemRep, Word64ElemRep, FloatElemRep, DoubleElemRep])

field :: Env -> FieldLabel -> IO ()
field e f = do
  nameOf e (flSelector f)
  str e (field_label (flLabel f))
  b_ e (flHasDuplicateRecordFields f == DuplicateRecordFields)
  b_ e (flHasFieldSelector f == FieldSelectors)

scaled :: Env -> Scaled Type -> IO ()
scaled e (Scaled m t) = ty e m >> ty e t

datacon :: Env -> DataCon -> IO ()
datacon e c = row e (datacons e) (getKey (getUnique c)) (`dataconRow` c) >>= n_ e

dataconRow :: Env -> DataCon -> IO ()
dataconRow e c
  | far_ e 1 (dataConName c) = nameOf e (dataConName c) >> n_ e 0
  | otherwise = do
      let (us, ex, eqs, theta, args, res) = dataConFullSig c
      nameOf e (dataConName c)
      n_ e (dataConTag c)
      b_ e (isVanillaDataCon c)
      b_ e (dataConIsInfix c)
      each e (var e) us
      each e (var e) ex
      each e (\(Bndr v s) -> var e v >> w e (flag (Invisible s))) (dataConUserTyVarBinders c)
      each e (\s -> let (v, t) = eqSpecPair s in var e v >> ty e t) eqs
      each e (ty e) theta
      each e (ty e) (dataConStupidTheta c)
      each e (scaled e) args
      ty e res
      each e (\(HsSrcBang _ u s) -> n_ e (3 * unpack u + strict s)) (dataConSrcBangs c)
      each e (field e) (dataConFieldLabels c)
      var e (dataConWorkId c)
      case dataConWrapId_maybe c of
        Nothing -> w e "None"
        Just wrap -> do
          w e "Wrapped"
          var e wrap
          each e (scaled e) (dataConRepArgTys c)
          each e (b_ e . isMarkedStrict) (dataConRepStrictness c)
          each e bang (dataConImplBangs c)
      n_ e (dataConRepArity c)
      n_ e (dataConSourceArity c)
      tycon e (dataConTyCon c)
      ty e (dataConRepType c)
      tycon e (promoteDataCon c)
  where
    unpack = \case NoSrcUnpack -> 0; SrcUnpack -> 1; SrcNoUnpack -> 2
    strict = \case NoSrcStrict -> 0; SrcLazy -> 1; SrcStrict -> 2
    bang = \case
      HsLazy -> w e "Lazy"
      HsStrict u -> w e "Strict" >> b_ e u
      HsUnpack k -> w e "Unpack" >> orNone e (co e) k

class_ :: Env -> Class -> IO ()
class_ e c = row e (classes e) (getKey (getUnique c)) (`classRow` c) >>= n_ e

classRow :: Env -> Class -> IO ()
classRow e c = do
  let (tvs, fds) = classTvsFds c
      far = far_ e 0 (className c)
  tycon e (classTyCon c)
  nameOf e (className c)
  each e (var e) tvs
  each e (\(a, b) -> each e (var e) a >> each e (var e) b) fds
  b_ e (isAbstractClass c || far)
  unless (isAbstractClass c || far) $ do
    each e (ty e) (classSCTheta c)
    each e (var e) (classSCSelIds c)
    each e at (classATItems c)
    each e op (classOpItems c)
    formula (classMinimalDef c)
  where
    at (ATI tc d) = tycon e tc >> case d of
      Nothing -> n_ e 0 >> n_ e 0
      Just (t, v) -> ty e t >> n_ e (case v of NoVI -> 0; VI {} -> 1)
    op (sel, d) = var e sel >> case d of
      Nothing -> n_ e 0 >> n_ e 0
      Just (n, VanillaDM) -> nameOf e n >> n_ e 0
      Just (n, GenericDM t) -> nameOf e n >> ty e t
    formula = \case
      F.Var n -> w e "Var" >> nameOf e n
      F.And fs -> w e "And" >> each e (formula . unLoc) fs
      F.Or fs -> w e "Or" >> each e (formula . unLoc) fs
      F.Parens f -> w e "Parens" >> formula (unLoc f)

patsyn :: Env -> PatSyn -> IO ()
patsyn e p = row e (patsyns e) (getKey (getUnique p)) (`patsynRow` p) >>= n_ e

patsynRow :: Env -> PatSyn -> IO ()
patsynRow e p = do
  let (us, req, ex, prov, _, res) = patSynSigBndr p
      binders = each e (\(Bndr v s) -> var e v >> w e (flag (Invisible s)))
      fun (n, t, v) = nameOf e n >> ty e t >> b_ e v
  nameOf e (patSynName p)
  each e (ty e) (patSynArgs p)
  b_ e (patSynIsInfix p)
  each e (field e) (patSynFieldLabels p)
  binders us
  each e (ty e) req
  binders ex
  each e (ty e) prov
  ty e res
  fun (patSynMatcher p)
  maybe (n_ e 0 >> n_ e 0 >> n_ e 0) fun (patSynBuilder p)

axiom :: Env -> CoAxiom br -> IO ()
axiom e a = row e (axioms e) (getKey (getUnique a) + 0x9e3779b97f4a7c15 * of_) (`axiomRow` a) >>= n_ e
  where
    -- `Rep T` and `Rep M.T` give two axioms with the same name.
    of_ = case [ getKey (getUnique tc) | b <- fromBranches (coAxiomBranches a), t <- coAxBranchLHS b, Just tc <- [tyConAppTyCon_maybe t] ] of { k : _ -> k; _ -> 0 }

axiomRow :: Env -> CoAxiom br -> IO ()
axiomRow e a = do
  let bs = fromBranches (coAxiomBranches a)
  nameOf e (coAxiomName a)
  w e (role (coAxiomRole a))
  tycon e (coAxiomTyCon a)
  names <- mapM (\b -> evaluate b >>= makeStableName) bs
  each e (\b -> do
    span_ e (coAxBranchSpan b)
    each e (var e) (coAxBranchTyVars b)
    each e (var e) (cab_eta_tvs b)
    each e (var e) (coAxBranchCoVars b)
    each e (w e . role) (coAxBranchRoles b)
    each e (ty e) (coAxBranchLHS b)
    ty e (coAxBranchRHS b)
    -- The place of each incompatible branch in this axiom, from 0.
    incomps <- forM (coAxBranchIncomps b) $ \i -> do
      n <- evaluate i >>= makeStableName
      return (fromMaybe (byContent i bs) (findIndex (== n) names))
    each e (n_ e) incomps) bs
  b_ e (length bs /= 1 || isClosed)
  b_ e (isImplicitCoAxiom a)
  where
    isClosed = case famTyConFlav_maybe (coAxiomTyCon a) of
      Just ClosedSynFamilyTyCon {} -> True
      _ -> False
    -- Loading an interface makes copies.
    byContent i bs = fromMaybe (-1) (findIndex (\b -> coAxBranchSpan b == coAxBranchSpan i && map varUnique (cab_tvs b) == map varUnique (cab_tvs i)) bs)

span_ :: Env -> SrcSpan -> IO ()
span_ e = \case
  RealSrcSpan s _ -> str e (srcSpanFile s) >> mapM_ (n_ e) [srcSpanStartLine s, srcSpanStartCol s, srcSpanEndLine s, srcSpanEndCol s]
  UnhelpfulSpan _ -> n_ e 0

instance_ :: Env -> ClsInst -> IO ()
instance_ e i = do
  line (out e)
  nameOf e (is_cls_nm i)
  each e (rough e) (is_tcs i)
  nameOf e (is_dfun_name i)
  each e (var e) (is_tvs i)
  class_ e (is_cls i)
  each e (ty e) (is_tys i)
  var e (is_dfun i)
  let (mode, text) = case overlapMode (is_flag i) of
        NoOverlap t -> ("None", t)
        Overlappable t -> ("Overlappable", t)
        Overlapping t -> ("Overlapping", t)
        Overlaps t -> ("Overlaps", t)
        Incoherent t -> ("Incoherent", t)
        NonCanonical t -> ("NonCanonical", t)
  w e mode >> source e text
  b_ e (isSafeOverlap (is_flag i))
  orphan e (is_orphan i)

rough :: Env -> RoughMatchTc -> IO ()
rough e = \case
  RM_KnownTc n -> nameOf e n
  RM_WildCard -> n_ e 0

famInstance :: Env -> FamInst -> IO ()
famInstance e i = do
  line (out e)
  axiom e (fi_axiom i)
  case fi_flavor i of
    SynFamilyInst -> n_ e 0
    DataFamilyInst tc -> tycon e tc
  nameOf e (fi_fam i)
  each e (rough e) (fi_tcs i)
  each e (var e) (fi_tvs i)
  each e (var e) (fi_cvs i)
  each e (ty e) (fi_tys i)
  ty e (fi_rhs i)
  orphan e (fi_orphan i)

-- ---- Programs ----

stubs :: Env -> ForeignStubs -> IO ()
stubs e = \case
  NoStubs -> w e "-"
  ForeignStubs (CHeader h) (CStub c _ _) -> do
    w e "Stubs"
    text_ h
    text_ c
  where text_ = str e . fsLit . showSDocUnsafe . pprCode

-- | The flags that the Core passes ask for: those that are on without @-O@, and those that are off.
usual, others :: [GeneralFlag]
usual =
  [ Opt_DoLambdaEtaExpansion, Opt_DoEtaReduction, Opt_SimplPreInlining, Opt_LocalFloatOut, Opt_LocalFloatOutTopLevel, Opt_IgnoreInterfacePragmas
  , Opt_OmitInterfacePragmas ]
others =
  [ Opt_EnableRewriteRules, Opt_CoreConstantFolding, Opt_CallArity, Opt_Exitification, Opt_Strictness, Opt_FullLaziness, Opt_Specialise, Opt_FloatIn, Opt_CSE
  , Opt_SpecConstr, Opt_LiberateCase, Opt_LateDmdAnal, Opt_LateSpecialise, Opt_StaticArgumentTransformation, Opt_CaseMerge, Opt_CaseFolding
  , Opt_NumConstantFolding, Opt_ExcessPrecision, Opt_PedanticBottoms, Opt_DictsCheap, Opt_DictsStrict, Opt_WorkerWrapper, Opt_CprAnal, Opt_CrossModuleSpecialise
  , Opt_SpecialiseAggressively, Opt_PolymorphicSpecialisation ]

-- | What the desugarer or the simplifier made, with the flags that differ from those of @-O0@, and GHC's unique counter when that is written.
writeGuts :: FilePath -> String -> DynFlags -> FamInstEnv -> ModGuts -> IO ()
writeGuts path stage flags away g = do
  o <- newOut
  e <- newEnv o
  w e "module" >> module_ o (mg_module g)
  w e "\nbinds" >> n_ e (length (mg_binds g)) >> mapM_ (bind e) (mg_binds g)
  w e "\ntycons" >> each e (tycon e) (mg_tcs g)
  w e "\ninsts" >> each e (instance_ e) (mg_insts g)
  w e "\nfaminsts" >> each e (famInstance e) (mg_fam_insts g)
  w e "\npatsyns" >> each e (patsyn e) (mg_patsyns g)
  w e "\nrules" >> each e (rule e) (mg_rules g)
  w e "\nforeign" >> stubs e (mg_foreign g)
  wiredIn e
  forSimplifier e
  known <- instancesOf e (away, mg_fam_inst_env g) (mg_fam_insts g)
  w e "\nknownfaminsts" >> each e (famInstance e) known
  f <- fronts e
  -- Only now has all been looked at that the next stage may look at, and reading interfaces takes numbers.
  changedFlags e flags
  w e "\ncounter" >> uniqueCounter >>= word o
  finish o path stage f

-- | Those of the flags that differ from what they are with @-O0@.
changedFlags :: Env -> DynFlags -> IO ()
changedFlags e flags = do
  let changed = [ '-' : drop 4 (show f) | f <- usual, not (gopt f flags) ] ++ [ '+' : drop 4 (show f) | f <- others, gopt f flags ]
        ++ [ "+StaticPointers" | xopt StaticPointers flags ] ++ [ "+Strict" | xopt Strict flags ]
        ++ [ "+RebindableSyntax" | xopt RebindableSyntax flags ] ++ [ "+LinearTypes" | xopt LinearTypes flags ]
        ++ [ "-StarIsType" | not (xopt StarIsType flags) ]
  w e "\nflags" >> each e (con (out e) . BB.string7) changed >> mapM_ (n_ e) [simplPhases flags, maxSimplIterations flags, simplTickFactor flags]

-- | The program before a pass of the optimiser, and which pass that is. What other modules declare is only named: whoever reads this has their
-- interface files. `opened` says which of them GHC had read by then, because only their rules are known.
writePass :: FilePath -> CoreToDo -> DynFlags -> [Module] -> ModGuts -> IO ()
writePass path pass flags read_ g = do
  o <- newOut
  e <- (\x -> x { reach = 0, home = Just (mg_module g), local = 5 }) <$> newEnv o
  w e "module" >> module_ o (mg_module g)
  w e "\nbinds" >> n_ e (length (mg_binds g)) >> mapM_ (bind e) (mg_binds g)
  w e "\ntycons" >> each e (tycon e) (mg_tcs g)
  w e "\ninsts" >> each e (instance_ e) (mg_insts g)
  w e "\nfaminsts" >> each e (famInstance e) (mg_fam_insts g)
  w e "\npatsyns" >> each e (patsyn e) (mg_patsyns g)
  w e "\nrules" >> each e (rule e) (mg_rules g)
  w e "\nforeign" >> stubs e (mg_foreign g)
  w e "\nknownfaminsts" >> each e (famInstance e) []
  w e "\nopened" >> each e (module_ o) read_
  w e "\norphans" >> each e (module_ o) (dep_orphs (mg_deps g))
  w e "\npass" >> passWords e pass
  wiredIn e
  f <- fronts e
  changedFlags e flags
  w e "\ncounter" >> uniqueCounter >>= word o
  finish o path "pass" f

-- | A pass and its parameters.
passWords :: Env -> CoreToDo -> IO ()
passWords e = \case
  CoreDoSimplify x -> do
    let m = so_mode x
    w e "Simplify"
    case sm_phase m of { InitialPhase -> w e "Initial"; Phase n -> w e "Phase" >> n_ e n; FinalPhase -> w e "Final" }
    n_ e (so_iterations x)
    mapM_ (b_ e) [ sm_rules m, sm_inline m, sm_eta_expand m, sm_cast_swizzle m, sm_case_case m, sm_pre_inline m, sm_do_eta_reduction m, sm_case_folding m, sm_case_merge m ]
    w e (case sm_float_enable m of { FloatDisabled -> "Disabled"; FloatNestedOnly -> "NestedOnly"; FloatEnabled -> "Enabled" })
  CoreDoFloatInwards -> w e "FloatInwards"
  CoreDoFloatOutwards s -> w e "FloatOutwards" >> n_ e (fromMaybe (-1) (floatOutLambdas s)) >> mapM_ (b_ e) [floatOutConstants s, floatOutOverSatApps s, floatToTopLevelOnly s]
  CoreLiberateCase -> w e "LiberateCase"
  CoreDoStaticArgs -> w e "StaticArgs"
  CoreDoCallArity -> w e "CallArity"
  CoreDoExitify -> w e "Exitify"
  CoreDoDemand before -> w e "Demand" >> b_ e before
  CoreDoCpr -> w e "Cpr"
  CoreDoWorkerWrapper -> w e "WorkerWrapper"
  CoreDoSpecialising -> w e "Specialise"
  CoreDoSpecConstr -> w e "SpecConstr"
  CoreCSE -> w e "CSE"
  _ -> w e "End"

-- | What tidying or CorePrep made, GHC's unique counter when the next stage got it, where that stage read an interface and how many numbers
-- that took, and what it knows by name.
writeCgGuts :: FilePath -> String -> Module -> Word64 -> (Word64, Word64) -> [TyCon] -> CoreProgram -> [TyThing] -> IO ()
writeCgGuts path stage m counter (at, moved) tcs binds known = do
  o <- newOut
  e <- (\x -> x { apart = True }) <$> newEnv o
  w e "module" >> module_ o m
  w e "\ncounter" >> mapM_ (word o) [counter, at, moved]
  w e "\nbinds" >> n_ e (length binds) >> mapM_ (bind e) binds
  w e "\ntycons" >> each e (tycon e) tcs
  w e "\nthings" >> each e (thing e) known
  wiredIn e
  fronts e >>= finish o path stage

-- | What CorePrep puts into programs.
prepKnows :: [TyThing]
prepKnows = AnId realWorldPrimId : ATyCon wordTyCon : map (AConLike . RealDataCon) [wordDataCon, nilDataCon, consDataCon]

-- | One entity.
thing :: Env -> TyThing -> IO ()
thing e = \case
  AnId i -> w e "Id" >> var e i
  AConLike (RealDataCon c) -> w e "DataCon" >> datacon e c
  AConLike (PatSynCon p) -> w e "PatSyn" >> patsyn e p
  ATyCon c -> w e "TyCon" >> tycon e c
  ACoAxiom a -> w e "Axiom" >> axiom e a

-- | `AvailInfo`: the type, or 0, and the names.
avail :: Env -> AvailInfo -> IO ()
avail e = \case
  Avail n -> n_ e 0 >> each e (nameOf e) [n]
  AvailTC n ns -> nameOf e n >> each e (nameOf e) ns

fixity :: Env -> Fixity -> IO ()
fixity e (Fixity s p d) = do
  w e "Fixity"
  case s of SourceText t -> str e t; NoSourceText -> n_ e 0
  n_ e p
  w e (case d of InfixL -> "InfixL"; InfixR -> "InfixR"; InfixN -> "InfixN")

-- | Has a declaration and all it brings written in full, as things that the program itself mentions.
near :: Env -> TyThing -> IO ()
near e t = void $ capture (out e) $ \o -> do
  let e' = e { out = o }
      all_ = t : implicitTyThings t
  mapM_ (thing e') all_
  sequence_ [tycon e' (promoteDataCon c) | AConLike (RealDataCon c) <- all_]
  case t of
    ATyCon tc | Just c <- tyConClass_maybe tc -> class_ e' c
    _ -> return ()

-- | What GHC knows without reading any file: the names whose uniques never change, and the entities that are wired in. Those of tuples and sums
-- with more than two parts are left out: there are thousands.
writeBuiltin :: FilePath -> IO ()
writeBuiltin path = do
  o <- newOut
  e <- newEnv o
  -- `word8TyCon` is wired in without being in the list. Quotations use it for strings with `#`.
  let tcs = primTyCons ++ wiredInTyCons ++ typeNatTyCons ++ [unrestrictedFunTyCon, word8TyCon]
      tuples = [t | n <- [0 .. 2], t <- [tupleTyCon Boxed n, tupleTyCon Unboxed n]] ++ [cTupleTyCon n | n <- [0, 2]] ++ [sumTyCon 2]
      ofTyCon t = ATyCon t : implicitTyConThings t
  w e "known" >> each e (nameOf e) knownKeyNames
  w e "\nthings" >> each e (thing e)
    (concatMap ofTyCon (tcs ++ tuples) ++ map AnId (wiredInIds ++ allThePrimOpIds ++ map primOpWrapperId allThePrimOps))
  -- `ghcPrimIface`
  w e "\nprim" >> module_ (out e) gHC_PRIM >> each e (avail e) ghcPrimExports
  each e (\(i, f) -> nameOf e (idName i) >> fixity e f)
    ((seqId, Fixity NoSourceText 0 InfixR) : [(primOpId op, f) | op <- allThePrimOps, Just f <- [primOpFixity op]])
  wiredIn e
  fronts e >>= finish o path "builtin"
