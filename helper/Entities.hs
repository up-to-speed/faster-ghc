{-# LANGUAGE BangPatterns #-}
{-# LANGUAGE LambdaCase #-}
-- | Turns GHC's entities into the records of docs/interfaces.md. An entity gets its index when it
-- is first mentioned; `drain` then fills in the records of everything mentioned so far.
module Entities
  ( E (..), newE, record, str, string, list, count
  , entOf, nameRef, drain, primitives
  , putInst, putFamInst, putComplete
  , unitW, moduleW, exportW, entW, idW, tyconW, dataconW, classW, instW, famW, patW, completeW
  ) where

import Control.Monad
import Data.Bits hiding (And)
import Data.IORef
import Data.List (elemIndex)
import qualified Data.List.NonEmpty as NE
import qualified Data.Map.Strict as M
import Data.Maybe
import Data.Word

import GHC.Builtin.Types
import GHC.Builtin.Types.Prim
import GHC.Core (isOrphan)
import GHC.Core.Class
import GHC.Core.Coercion (coercionRKind)
import GHC.Core.Coercion.Axiom
import GHC.Core.ConLike
import GHC.Core.DataCon
import GHC.Core.FamInstEnv
import GHC.Core.InstEnv
import GHC.Core.PatSyn
import GHC.Core.TyCo.Rep
import GHC.Core.TyCon
import GHC.Core.Type
import GHC.Data.BooleanFormula
import GHC.Data.FastString
import GHC.Tc.Utils.TcType (tcSplitDFunTy)
import GHC.Types.Basic
import GHC.Types.CompleteMatch
import GHC.Types.FieldLabel
import GHC.Types.Fixity
import GHC.Types.Id
import GHC.Types.Id.Info
import GHC.Types.Name
import GHC.Types.Name.Env
import GHC.Types.SrcLoc
import GHC.Types.TyThing
import GHC.Types.TypeEnv
import GHC.Types.Unique.DSet
import GHC.Types.Unique.FM
import GHC.Types.Var
import GHC.Types.Var.Env
import GHC.Unit
import GHC.Unit.Module.ModDetails
import GHC.Unit.Module.ModIface

import Compat (declarationWarning, isOrphanFamily, mangledText, methodClass, selectorField, sourceMark, sourceText, space)
import Earlier
import Load (Loaded (..))
import Reps
import Tables

data E = E
  { eStrOff :: !Buf, eStr :: !Bytes, eStrIx :: !(IORef (UniqFM FastString Word32))
  , eWords :: !Words, eTypes :: !Types
  , eUnits :: !Buf, eModules :: !Buf, eExports :: !Buf, eEnts :: !Buf, eIds :: !Buf, eTycons :: !Buf
  , eDatacons :: !Buf, eClasses :: !Buf, eInsts :: !Buf, eFams :: !Buf, ePats :: !Buf, eCompletes :: !Buf
  , eModIx :: !(ModuleEnv Word32)
  , eEntIx :: !(IORef (NameEnv Word32))
  , eWork :: !(IORef [(Word32, TyThing)])
  , eThings :: !(IORef [TyThing])
  , eFamEnvs :: !FamInstEnvs
  , eEnvs :: !(ModuleEnv TypeEnv)
  , eIfaces :: !(ModuleEnv ModIface)
  , eOdd :: !(IORef (M.Map String Int))
  , eEarlier :: !(Maybe Earlier)
  , eAsk :: Name -> IO (Maybe TyThing)
    -- ^ Has GHC look for what a module declares that the earlier database has.
  , eFace :: Module -> IO (Maybe ModIface)
    -- ^ The same for its interface.
  }

-- | Words per record of the sections the exporter writes, in section order.
unitW, moduleW, exportW, entW, idW, tyconW, dataconW, classW, instW, famW, patW, completeW :: Int
unitW = 6; moduleW = 12; exportW = 4; entW = 8; idW = 9; tyconW = 16; dataconW = 20; classW = 13
instW = 12; famW = 11; patW = 15; completeW = 3

-- | An empty database, or one that starts from an earlier one.
newE :: Maybe Earlier -> (Name -> IO (Maybe TyThing)) -> (Module -> IO (Maybe ModIface)) -> ModuleEnv Word32 -> FamInstEnvs -> [Loaded] -> IO E
newE earlier ask face ix fams ls = do
  off <- maybe (newBuf >>= \b -> bufPushAll b [0, 0] >> pure b) (pure . offsets) earlier
  ts <- maybe newTypes (typesWith . (`sectionOf` 3)) earlier
  ws <- maybe newWords ((`wordsWith` ts) . (`sectionOf` 2)) earlier
  let table s w = maybe (newBuf >>= \b -> bufPushAll b (replicate w 0) >> pure b) (pure . (`sectionOf` s)) earlier
  E off <$> maybe newBytes (pure . bytes) earlier <*> newIORef emptyUFM <*> pure ws <*> pure ts
    <*> table 4 unitW <*> table 5 moduleW <*> table 6 exportW <*> table 7 entW <*> table 8 idW <*> table 9 tyconW
    <*> table 10 dataconW <*> table 11 classW <*> table 12 instW <*> table 13 famW <*> table 14 patW <*> table 15 completeW
    <*> pure ix <*> newIORef emptyNameEnv <*> newIORef [] <*> newIORef [] <*> pure fams
    <*> pure (mkModuleEnv [(lModule l, md_types (lDetails l)) | l <- ls])
    <*> pure (mkModuleEnv [(lModule l, lIface l) | l <- ls])
    <*> newIORef M.empty <*> pure earlier <*> pure ask <*> pure face

-- | Counts something the format can't express, for the report at the end.
leave :: E -> String -> IO ()
leave e what = modifyIORef' (eOdd e) (M.insertWith (+) what 1)

str :: E -> FastString -> IO Word32
str e s
  | nullFS s = pure 0
  | otherwise = do
      ix <- readIORef (eStrIx e)
      case lookupUFM ix s of
        Just i -> pure i
        Nothing -> do
          known <- maybe (pure 0) (`findString` s) (eEarlier e)
          !i <- if known /= 0 then pure known else do
            n <- bufLen (eStrOff e)
            putBytes (eStr e) (bytesFS s)
            end <- bytesLen (eStr e)
            bufPush (eStrOff e) (fromIntegral end)
            pure (fromIntegral n - 1)
          writeIORef (eStrIx e) $! addToUFM ix s i
          pure i

string :: E -> String -> IO Word32
string e = str e . mkFastString

list :: E -> [Word32] -> IO Word32
list e = putList (eWords e)

-- | Appends a record and returns its index.
record :: Buf -> Int -> [Word32] -> IO Word32
record b w xs = do
  n <- bufLen b
  bufPushAll b xs
  pure $! fromIntegral (n `quot` w)

-- ---------------------------------------------------------------------------------------------
-- Entities

entOf :: E -> TyThing -> IO Word32
entOf e thing = do
  let n = getName thing
  ix <- readIORef (eEntIx e)
  case lookupNameEnv ix n of
    Just i -> pure i
    Nothing -> known e n (textOf thing) (spaceOf thing) >>= \case
      Just i -> pure i
      Nothing -> do
        i <- record (eEnts e) entW (replicate entW 0)
        writeIORef (eEntIx e) $! extendNameEnv ix n i
        modifyIORef' (eWork e) ((i, thing) :)
        pure i

-- | The number that something already has in the earlier database, if any: by its name, that name as users write it, and its namespace.
known :: E -> Name -> FastString -> Word32 -> IO (Maybe Word32)
known e n text ns = case eEarlier e of
  Just old | Just m <- nameModule_maybe n, Just home <- lookupModuleEnv (eModIx e) m, isNothing (lookupModuleEnv (eEnvs e) m) -> do
    name <- findString old text
    symbol <- if mangled == text then pure 0 else findString old mangled
    i <- if name == 0 || mangled /= text && symbol == 0 then pure 0 else findEntity old name symbol ns home
    if i == 0 then pure Nothing else do
      modifyIORef' (eEntIx e) (\ix -> extendNameEnv ix n i)
      pure (Just i)
  _ -> pure Nothing
  where mangled = mangledText (nameOccName n)

-- | A name as users write it.
textOf :: TyThing -> FastString
textOf = \case
  AnId x -> sourceText x
  thing -> occNameFS (getOccName thing)

-- | The namespace of an entity, as in ENTS.
spaceOf :: TyThing -> Word32
spaceOf = \case
  AnId x | RecSelId {} <- idDetails x, isJust (selectorField x) -> 4
         | otherwise -> 1
  ATyCon _ -> 3
  AConLike _ -> 2
  ACoAxiom _ -> 0

tyconRef :: E -> TyCon -> IO Word32
tyconRef e tc = case isPromotedDataCon_maybe tc of
  Just dc -> dataconRef e dc
  Nothing -> entOf e (ATyCon tc)

dataconRef :: E -> DataCon -> IO Word32
dataconRef e = entOf e . AConLike . RealDataCon

conlikeRef :: E -> ConLike -> IO Word32
conlikeRef e = entOf e . AConLike

idRef :: E -> Id -> IO Word32
idRef e = entOf e . AnId

-- | What a name stands for. GHC builds some functions in (`lazy`, `oneShot`); the interface of the
-- module that defines them knows more, such as how many arguments their code takes.
thingOf :: E -> Name -> Maybe TyThing
thingOf e n = case declared of
  Just t@(AnId _) -> Just t
  _ | Just t <- wiredInNameTyThing_maybe n -> Just t
    | otherwise -> declared
  where declared = nameModule_maybe n >>= lookupModuleEnv (eEnvs e) >>= \env -> lookupNameEnv env n

nameRef :: E -> Name -> IO Word32
nameRef e n = case thingOf e n of
  Just t -> entOf e t
  Nothing -> do
    ix <- readIORef (eEntIx e)
    case lookupNameEnv ix n of
      Just i -> pure i
      Nothing -> known e n (occNameFS occ) (space occ) >>= \case
        Just i -> pure i
        Nothing -> eAsk e n >>= \case
          Just t -> entOf e t
          Nothing -> leave e ("name without a definition: " ++ occNameString occ) >> pure 0
  where occ = nameOccName n

-- | Adds what no interface declares: tuples and sums of every size, and the types of GHC.Prim.
-- Must come before any other entity, because the first 200 have fixed numbers.
primitives :: E -> IO ()
primitives e = mapM_ (entOf e . ATyCon) $
  map (tupleTyCon Boxed) (0 : [2 .. 64]) ++ map (tupleTyCon Unboxed) [0 .. 64]
    ++ map cTupleTyCon (0 : [2 .. 64]) ++ map sumTyCon [2 .. 8] ++ primTyCons

-- | Fills in entities until none are left.
drain :: E -> IO ()
drain e = readIORef (eWork e) >>= \case
  [] -> pure ()
  work -> do
    writeIORef (eWork e) []
    modifyIORef' (eThings e) (map snd work ++)
    forM_ (reverse work) (uncurry (fill e))
    drain e

fill :: E -> Word32 -> TyThing -> IO ()
fill e i thing = do
  let n = getName thing
      occ = nameOccName n
      m = nameModule n
  iface <- maybe (eFace e m) (pure . Just) (lookupModuleEnv (eIfaces e) m)
  (kind, ns, flags, detail, parent) <- case thing of
    AnId x -> fillId e i x
    ATyCon tc -> fillTycon e i tc
    AConLike (RealDataCon dc) -> fillDatacon e i dc
    AConLike (PatSynCon ps) -> fillPatsyn e i ps
    ACoAxiom _ -> pure (0, 0, 0, 0, 0)
  let source = textOf thing
      mangled = mangledText occ
  name <- str e source
  symbol <- if mangled == source then pure 0 else str e mangled
  let fixity = case iface >>= \f -> mi_fix_fn (mi_final_exts f) occ of
        Nothing -> 0
        Just (Fixity _ p d) -> fromIntegral p + 1 .|. (case d of { InfixL -> 0; InfixR -> 1; InfixN -> 2 }) `shiftL` 8
  warning <- maybe (pure 0) (string e) (iface >>= \f -> declarationWarning f occ)
  let at = fromIntegral i * entW
      modIx = fromMaybe 0 (lookupModuleEnv (eModIx e) m)
  when (modIx == 0) $ leave e "entity of a module outside the closure"
  forM_ (zip [0 ..] [name, kind .|. ns `shiftL` 8 .|. flags `shiftL` 16, modIx, detail, parent, fixity, warning, symbol]) $
    \(k, x) -> bufSet (eEnts e) (at + k) x

type Filled = (Word32, Word32, Word32, Word32, Word32)

-- ---------------------------------------------------------------------------------------------
-- Types

-- | Type variables in scope: the entity's telescope, and binders of enclosing foralls with the
-- level each was bound at.
data Scope = Scope !(VarEnv Word32) !(VarEnv (Int, Word32)) !Int

params :: [TyVar] -> Scope
params vs = Scope (mkVarEnv (zip vs [0 ..])) emptyVarEnv 0

node :: E -> Word32 -> Word32 -> Word32 -> Word32 -> IO Word32
node e = putType (eTypes e)

ty :: E -> Scope -> Type -> IO Word32
ty e sc@(Scope ps bs level) t = case t of
  TyVarTy v
    | Just i <- lookupVarEnv ps v -> node e 6 i 0 0
    | Just (l, i) <- lookupVarEnv bs v -> node e 7 (fromIntegral (level - l - 1)) i 0
    | otherwise -> leave e "type variable out of scope" >> node e 6 0xFFFF 0 0
  AppTy f a -> do
    f' <- ty e sc f
    a' <- ty e sc a
    node e 2 f' a' 0
  TyConApp tc args -> tyApp e sc tc args
  FunTy af m a r -> do
    a' <- ty e sc a
    r' <- ty e sc r
    if isInvisibleFunArg af then node e 4 a' r' 0 else do
      m' <- if isManyTy m then pure 0 else ty e sc m
      node e 3 a' r' m'
  ForAllTy {} -> do
    let (vs, body) = foralls t
        bs' = extendVarEnvList bs [(binderVar b, (level, i)) | (b, i) <- zip vs [0 ..]]
        inner = Scope ps bs' (level + 1)
    binders <- telescope e inner [(binderVar b, visibility (binderFlag b)) | b <- vs]
    body' <- ty e inner body
    node e 5 binders (fromIntegral (length vs)) body'
  LitTy (NumTyLit n) -> do
    when (n >= 2 ^ (64 :: Int)) $ leave e "type-level number over 64 bits"
    node e 8 (fromIntegral n) (fromIntegral (n `shiftR` 32)) 0
  LitTy (StrTyLit s) -> str e s >>= \s' -> node e 9 s' 0 0
  LitTy (CharTyLit c) -> node e 10 (fromIntegral (fromEnum c)) 0 0
  CastTy t' _ -> ty e sc t'
  CoercionTy _ -> leave e "coercion as a type argument" >> node e 6 0xFFFF 0 0

-- | The foralls at the front of a type, without looking through synonyms.
foralls :: Type -> ([ForAllTyBinder], Type)
foralls (ForAllTy b t) = let (bs, r) = foralls t in (b : bs, r)
foralls (CastTy t _) = foralls t
foralls t = ([], t)

tyApp :: E -> Scope -> TyCon -> [Type] -> IO Word32
tyApp e sc tc args
  | tc == tYPETyCon, [r] <- args, isLiftedRuntimeRep r = con liftedTypeKindTyCon []
  | tc == cONSTRAINTTyCon, [r] <- args, isLiftedRuntimeRep r = con constraintKindTyCon []
  | tc == fUNTyCon = case args of
      [m, _, _, a, r] -> do
        a' <- ty e sc a
        r' <- ty e sc r
        m' <- if isManyTy m then pure 0 else ty e sc m
        node e 3 a' r' m'
      -- Partly applied: only the argument's type can be there.
      _ -> con tc (drop 3 args)
  | isTypeSynonymTyCon tc || isFamilyTyCon tc, (now, _ : _) <- splitAt (tyConArity tc) args = do
      let seen = visible tc now
      f <- con tc seen
      foldM (\g a -> ty e sc a >>= \a' -> node e 2 g a' 0) f (drop (length seen) (visible tc args))
  | otherwise = con tc (visible tc args)
  where
    con c as = do
      r <- tyconRef e c
      as' <- mapM (ty e sc) as
      l <- list e as'
      node e 1 r l (fromIntegral (length as))

visibility :: ForAllTyFlag -> Word32
visibility = \case { Inferred -> 0; Specified -> 1; Required -> 2 }

-- | Stores binders: each a variable and its `visibility | role << 4`.
telescope :: E -> Scope -> [(TyVar, Word32)] -> IO Word32
telescope e sc bs = do
  ws <- forM bs $ \(v, bits) -> do
    n <- str e (occNameFS (getOccName v))
    k <- ty e sc (tyVarKind v)
    pure [n, k, bits]
  list e (concat ws)

types :: E -> Scope -> [Type] -> IO Word32
types e sc ts = mapM (ty e sc) ts >>= list e

count :: [a] -> Word32
count = fromIntegral . length

-- ---------------------------------------------------------------------------------------------
-- Functions and variables

fillId :: E -> Word32 -> Id -> IO Filled
fillId e i x = do
  let (vs, body) = foralls (idType x)
      sc = params (map binderVar vs)
      occ = occNameString (getOccName x)
  bs <- telescope e sc [(binderVar b, visibility (binderFlag b)) | b <- vs]
  t <- ty e sc body
  (flavour, extra, ns, flags, parent) <- case idDetails x of
    RecSelId { sel_tycon = p, sel_naughty = naughty } | Just fl <- selectorField x -> do
      let has c = any ((== flSelector fl) . flSelector) (conLikeFieldLabels c)
          (cons, thing) = case p of
            RecSelData tc -> (map RealDataCon (tyConDataCons tc), ATyCon tc)
            RecSelPatSyn ps -> ([PatSynCon ps], AConLike (PatSynCon ps))
      rs <- mapM (conlikeRef e) (filter has cons)
      l <- list e (count rs : rs)
      up <- case thing of { ATyCon tc -> userTycon e tc; _ -> entOf e thing }
      let noSel = case flHasFieldSelector fl of { FieldSelectors -> 0; NoFieldSelectors -> 1 }
      pure (1, l, 4, noSel .|. (if naughty then 2 else 0), up)
    _ | Just cls <- methodClass x -> do
      up <- tyconRef e (classTyCon cls)
      let k = fromMaybe 0 (elemIndex x (map fst (classOpItems cls)))
      pure (2, fromIntegral k, 1, 0, up)
    DFunId _ -> pure (3, 0, 1, 0, 0)
    PrimOpId _ _ -> pure (4, 0, 1, 0, 0)
    FCallId _ -> pure (5, 0, 1, 0, 0)
    _ | take 3 occ == "$dm" -> pure (6, 0, 1, 0, 0)
      | hasNoCode x -> pure (7, 0, 1, 0, 0)
      | take 2 occ `elem` ["$m", "$b"] -> pure (8, 0, 1, 0, 0)
      | otherwise -> pure (0, 0, 1, 0, 0)
  let reps = argReps (eFamEnvs e) (idArity x) (idType x)
      own = case kindReps (typeKind (idType x)) of { Just [r] -> repCode r; Just [] -> 10; Just _ -> 11; Nothing -> 0 }
  l <- list e reps
  d <- record (eIds e) idW [i, bs, count vs, t, flavour, extra, count reps, l, own]
  pure (1, ns, flags, d, parent)

-- | The type a user names for a constructor or field: the family, for a data instance.
userTycon :: E -> TyCon -> IO Word32
userTycon e tc = tyconRef e (maybe tc fst (tyConFamInst_maybe tc))

-- ---------------------------------------------------------------------------------------------
-- Type constructors and classes

roleCode :: Role -> Word32
roleCode = \case { Nominal -> 1; Representational -> 2; Phantom -> 3 }

tyconScope :: TyCon -> Scope
tyconScope tc = params (ordered tc (binderVars (tyConBinders tc)))

tyconTelescope :: E -> TyCon -> IO Word32
tyconTelescope e tc = telescope e (tyconScope tc)
  (ordered tc [(binderVar b, vis b .|. roleCode r `shiftL` 4) | (b, r) <- zip (tyConBinders tc) (tyConRoles tc ++ repeat Nominal)])
  where vis b = case binderFlag b of { NamedTCB f -> visibility f; _ -> 2 }

fillTycon :: E -> Word32 -> TyCon -> IO Filled
fillTycon e i tc = do
  let sc = tyconScope tc
      binders = tyConBinders tc
      cons = tyConDataCons tc
      flavour :: Word32
      flavour
        | isUnboxedTupleTyCon tc = 10
        | isUnboxedSumTyCon tc = 12
        | isClassTyCon tc = 4
        | isBasicKind tc = 8
        | isTypeSynonymTyCon tc = 3
        | isJust (tyConFamInst_maybe tc) = 9
        | isDataFamilyTyCon tc = 7
        | isJust (isBuiltInSynFamTyCon_maybe tc) = 11
        | isOpenTypeFamilyTyCon tc = 5
        | isTypeFamilyTyCon tc = 6
        | isPrimTyCon tc = 8
        | isNewTyCon tc = 2
        | isAbstractTyCon tc = 13
        | otherwise = 1
      kind = tyConResKind tc
      injective = case tyConInjectivityInfo tc of { Injective is | isFamilyTyCon tc -> is; _ -> [] }
      flags = (if isGadtSyntaxTyCon tc then 1 else 0)
          .|. (if not (null cons) && all (null . dataConRepArgTys) cons then 2 else 0)
          .|. (if flavour `elem` [10, 12] || isUnlifted kind then 4 else 0)
          .|. (if isClassTyCon tc || givesConstraint kind then 8 else 0)
          .|. (if flavour == 9 && isNewTyCon tc then 16 else 0)
          .|. (if or injective then 32 else 0)
      rep | flavour `elem` [10, 12] = 11
          | otherwise = case kindReps kind of { Just [r] -> repCode r; Just [] -> 10; Just _ -> 11; Nothing -> 0 }
  bs <- tyconTelescope e tc
  k <- ty e sc kind
  cs <- mapM (dataconRef e) cons >>= list e
  rhs <- if flavour == 8 then pure 0 else case synTyConDefn_maybe tc of
    Just (_, t) -> ty e sc t
    Nothing | isNewTyCon tc -> ty e sc (snd (newTyConRhs tc))
            | otherwise -> pure 0
  cls <- maybe (pure 0) (fillClass e i) (tyConClass_maybe tc)
  assoc <- maybe (pure 0) (tyconRef e) (tyConAssoc_maybe tc)
  (family, as, asN) <- case tyConFamInst_maybe tc of
    Just (f, ts) -> do
      let ts' = visible f ts
      f' <- tyconRef e f
      l <- types e sc ts'
      pure (f', l, count ts')
    Nothing | or injective -> do
                let is = ordered tc injective
                l <- list e [if b then 1 else 0 | b <- is]
                pure (assoc, l, count is)
            | otherwise -> pure (assoc, 0, 0)
  eqs <- case isClosedSynFamilyTyConWithAxiom_maybe tc of
    Just ax -> closedEquations e i tc (fromBranches (coAxiomBranches ax))
    Nothing -> pure 0
  let arity = count (filter isVisibleTyConBinder binders)
  d <- record (eTycons e) tyconW
    [i, flavour, bs, count binders, arity, k, cs, count cons, rhs, flags, rep, cls, family, as, asN, eqs]
  pure (2, 3, 0, d, assoc)

givesConstraint :: Kind -> Bool
givesConstraint k = case splitTyConApp_maybe k of
  Just (tc, _) -> tc == cONSTRAINTTyCon
  Nothing -> False

fillClass :: E -> Word32 -> Class -> IO Word32
fillClass e i cls = do
  let tc = classTyCon cls
      sc = tyconScope tc
      vars = ordered tc (binderVars (tyConBinders tc))
      at v = maybe 0 fromIntegral (elemIndex v vars) :: Word32
      (_, deps) = classTvsFds cls
  supers <- types e sc (classSCTheta cls)
  methods <- forM (classOpItems cls) $ \(x, dm) -> do
    r <- idRef e x
    case dm of
      Nothing -> pure [r, 0, 0]
      Just (n, VanillaDM) -> nameRef e n >>= \d -> pure [r, 1, d]
      Just (n, GenericDM _) -> nameRef e n >>= \d -> pure [r, 2, d]
  ms <- list e (concat methods)
  fds <- list e (concat [count xs : map at xs ++ count ys : map at ys | (xs, ys) <- deps])
  assocs <- forM (classATItems cls) $ \(ATI f def) -> do
    r <- tyconRef e f
    d <- maybe (pure 0) (assocDefault e r f . fst) def
    pure [r, d]
  as <- list e (concat assocs)
  dict <- maybe (pure 0) (dataconRef e) (listToMaybe (tyConDataCons tc))
  minimal <- formula e (classMinimalDef cls)
  l <- list e minimal
  record (eClasses e) classW
    [ i, supers, count (classSCTheta cls), ms, count (classOpItems cls), fds, count deps
    , as, count (classATItems cls), dict, l, count minimal, if isNewTyCon tc then 1 else 0 ]

-- | A minimal definition in prefix form; empty when nothing is required.
formula :: E -> BooleanFormula Name -> IO [Word32]
formula e = \case
  Var n -> nameRef e n >>= \r -> pure [1, r]
  Parens f -> formula e (unLoc f)
  And [] -> pure []
  And fs -> branch 2 fs
  Or fs -> branch 3 fs
  where branch k fs = mapM (formula e . unLoc) fs >>= \xs -> pure (k : count fs : concat xs)

-- ---------------------------------------------------------------------------------------------
-- Data constructors

fillDatacon :: E -> Word32 -> DataCon -> IO Filled
fillDatacon e i dc = do
  let tc = dataConTyCon dc
      (univs0, exs, eqs, theta, args, _) = dataConFullSig dc
      univs = ordered tc univs0
      sc = params (univs ++ exs)
      at v = maybe 0 fromIntegral (elemIndex v univs) :: Word32
      fields = map scaledThing args
      bangs = dataConImplBangs dc
      -- GADT equalities come first among what a constructor holds and take no room.
      held = concatMap (repsOf . scaledThing) (drop (length eqs) (dataConRepArgTys dc))
      isLazy = \case { HsLazy -> True; _ -> False }
  r <- tyconRef e tc
  bs <- telescope e sc ([(v, 0) | v <- univs] ++ [(v, 0) | v <- exs])
  eqs' <- fmap concat $ forM eqs $ \q -> do
    let (v, t) = eqSpecPair q
    t' <- ty e sc t
    pure [at v, t']
  eqList <- list e eqs'
  ctx <- types e sc theta
  fs <- types e sc fields
  labels <- if null (dataConFieldLabels dc) then pure 0
            else mapM (nameRef e . flSelector) (dataConFieldLabels dc) >>= list e
  let marks = zipWith (\src b -> sourceMark src + (case b of { HsUnpack _ -> 16; _ -> 0 })) (dataConSrcBangs dc) bangs
      decided = [if isLazy b then 0 else 1 | b <- bangs]
  strict <- list e (decided ++ marks)
  reps <- list e held
  shapes <- zipWithM (rebuild e) fields bangs
  how <- if all (== [0]) shapes then pure 0 else list e (concat shapes)
  let (uvs, body) = foralls (dataConNonlinearType dc)
      usc = params (map binderVar uvs)
  ubs <- telescope e usc [(binderVar b, visibility (binderFlag b)) | b <- uvs]
  uty <- ty e usc body
  d <- record (eDatacons e) dataconW
    [ i, r, fromIntegral (dataConTag dc), bs, count univs, count exs, eqList, count eqs, ctx, count theta
    , fs, count fields, labels, strict, reps, count held, how, ubs, count uvs, uty ]
  up <- userTycon e tc
  let flags = (if isJust (dataConWrapId_maybe dc) then 1 else 0)
          .|. (if dataConIsInfix dc then 2 else 0)
          .|. (if isNewTyCon tc then 4 else 0)
          .|. (if isClassTyCon tc then 8 else 0)
  pure (3, 2, flags, d, up)

-- | How to rebuild a field from what the object holds.
rebuild :: E -> Type -> HsImplBang -> IO [Word32]
rebuild e t = \case
  HsUnpack co
    | Just (tc, as) <- splitTyConApp_maybe (maybe t coercionRKind co) -> case tyConDataCons tc of
        [dc] -> do
          r <- dataconRef e dc
          inner <- zipWithM (rebuild e) (map scaledThing (dataConInstOrigArgTys dc as)) (dataConImplBangs dc)
          pure (1 : r : concat inner)
        _ -> leave e "field unpacked from a sum" >> pure [3]
    | otherwise -> leave e "field unpacked from an unknown type" >> pure [3]
  _ | Just (tc, as) <- splitTyConApp_maybe t, isUnboxedTupleTyCon tc -> do
        inner <- mapM (\a -> rebuild e a HsLazy) (dropRuntimeRepArgs as)
        pure (2 : count inner : concat inner)
    | otherwise -> pure [0]

-- ---------------------------------------------------------------------------------------------
-- Pattern synonyms

fillPatsyn :: E -> Word32 -> PatSyn -> IO Filled
fillPatsyn e i ps = do
  let (univs, req, exs, prov, args, res) = patSynSig ps
      ubs = patSynUnivTyVarBinders ps
      ebs = patSynExTyVarBinders ps
      sc = params (univs ++ exs)
      vis b = case binderFlag b of { InferredSpec -> 0; SpecifiedSpec -> 1 }
      ctx = types e sc
      (matcher, _, matcherVoid) = patSynMatcher ps
  bs <- telescope e sc [(binderVar b, vis b) | b <- ubs ++ ebs]
  r <- ctx req
  p <- ctx prov
  as <- ctx (map scaledThing args)
  t <- ty e sc res
  labels <- if null (patSynFieldLabels ps) then pure 0
            else mapM (nameRef e . flSelector) (patSynFieldLabels ps) >>= list e
  m <- nameRef e matcher
  (b, bVoid) <- case patSynBuilder ps of
    Nothing -> pure (0, False)
    Just (n, _, v) -> nameRef e n >>= \x -> pure (x, v)
  let flags = (if matcherVoid then 1 else 0) .|. (if bVoid then 2 else 0) .|. (if patSynIsInfix ps then 4 else 0)
  d <- record (ePats e) patW
    [i, bs, count univs, count exs, r, count req, p, count prov, as, count args, t, labels, m, b, flags]
  pure (4, 2, 0, d, 0)

-- ---------------------------------------------------------------------------------------------
-- Instances and equations

-- | The kinds an instance or equation fixes for invisible arguments; none when they are all
-- distinct variables, which match anything.
fixedKinds :: E -> Scope -> TyCon -> [Type] -> IO (Word32, Word32)
fixedKinds e sc tc args
  | all isTyVarTy hidden && distinct (mapMaybe getTyVar_maybe hidden) = pure (0, 0)
  | otherwise = types e sc hidden >>= \l -> pure (l, count hidden)
  where
    hidden = fst (partitionInvisibleTypes tc args)
    distinct vs = sizeVarEnv (mkVarEnv [(v, ()) | v <- vs]) == length vs

sizeVarEnv :: VarEnv a -> Int
sizeVarEnv = sizeUFM

orphanBit :: Bool -> Word32
orphanBit b = if b then 1 else 0

putInst :: E -> Word32 -> ClsInst -> IO ()
putInst e m inst = do
  let dfun = instanceDFunId inst
      (tvs, theta, cls, tys) = tcSplitDFunTy (idType dfun)
      sc = params tvs
      tc = classTyCon cls
      mode = case overlapMode (is_flag inst) of
        NoOverlap _ -> 0; Overlappable _ -> 1; Overlapping _ -> 2; Overlaps _ -> 3; _ -> 4
      heads = map expandTypeSynonyms (visible tc tys)
  c <- tyconRef e tc
  d <- idRef e dfun
  bs <- telescope e sc [(v, 1) | v <- tvs]
  h <- types e sc heads
  ctx <- types e sc theta
  (ks, kn) <- fixedKinds e sc tc tys
  void $ record (eInsts e) instW
    [c, d, bs, count tvs, h, count heads, ctx, count theta, mode .|. orphanBit (isOrphan (is_orphan inst)) `shiftL` 4, m, ks, kn]

putFamInst :: E -> Word32 -> FamInst -> IO ()
putFamInst e m inst = case fi_flavor inst of
  DataFamilyInst tc | Just (f, args) <- tyConFamInst_maybe tc -> do
    let vars = binderVars (tyConBinders tc)
        sc = params vars
        heads = map expandTypeSynonyms (visible f args)
    f' <- tyconRef e f
    bs <- telescope e sc [(v, 0) | v <- vars]
    l <- types e sc heads
    r <- ty e sc (mkTyConApp tc (mkTyVarTys vars))
    (ks, kn) <- fixedKinds e sc f args
    void $ record (eFams e) famW [f', bs, count vars, l, count heads, r, ks, kn, orphan .|. 2, m, 0]
  _ -> do
    let b = coAxiomSingleBranch (famInstAxiom inst)
        f = coAxiomTyCon (famInstAxiom inst)
    f' <- tyconRef e f
    putEquation e f' f m orphan 0 b
  where orphan = orphanBit (isOrphanFamily inst)

putEquation :: E -> Word32 -> TyCon -> Word32 -> Word32 -> Word32 -> CoAxBranch -> IO ()
putEquation e f' f m flags apart b = do
  let sc = params (cab_tvs b)
      heads = map expandTypeSynonyms (visible f (cab_lhs b))
  bs <- telescope e sc [(v, 0) | v <- cab_tvs b]
  l <- types e sc heads
  r <- ty e sc (cab_rhs b)
  (ks, kn) <- fixedKinds e sc f (cab_lhs b)
  void $ record (eFams e) famW [f', bs, count (cab_tvs b), l, count heads, r, ks, kn, flags, m, apart]

closedEquations :: E -> Word32 -> TyCon -> [CoAxBranch] -> IO Word32
closedEquations _ _ _ [] = pure 0
closedEquations e i tc branches = do
  first <- (`quot` famW) <$> bufLen (eFams e)
  let m = fromMaybe 0 (lookupModuleEnv (eModIx e) (nameModule (getName tc)))
      earlier = zip branches (NE.toList (NE.inits branches))
  forM_ earlier $ \(b, before) -> do
    let clashes = [k | (k, a) <- zip [0 ..] before, not (compatibleBranches a b)]
    apart <- if null clashes then pure 0 else list e (count clashes : clashes)
    putEquation e i tc m 0 apart b
  pure (fromIntegral first)

-- | An associated type's default, written over the family's own parameters.
assocDefault :: E -> Word32 -> TyCon -> Type -> IO Word32
assocDefault e f' f rhs = do
  let sc = tyconScope f
      n = length (filter isVisibleTyConBinder (tyConBinders f))
      m = fromMaybe 0 (lookupModuleEnv (eModIx e) (nameModule (getName f)))
  bs <- tyconTelescope e f
  ps <- mapM (\k -> node e 6 k 0 0) (take n [0 ..])
  l <- list e ps
  r <- ty e sc rhs
  record (eFams e) famW [f', bs, count (tyConBinders f), l, fromIntegral n, r, 0, 0, 4, m, 0]

putComplete :: E -> CompleteMatch -> IO ()
putComplete e c = do
  rs <- mapM (conlikeRef e) (uniqDSetToList (cmConLikes c))
  l <- list e rs
  t <- maybe (pure 0) (tyconRef e) (cmResultTyCon c)
  void $ record (eCompletes e) completeW [l, count rs, t]

