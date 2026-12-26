{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE OverloadedStrings #-}
-- | One line of text for everything in the database, printed straight from GHC's data rather than
-- from the tables. fhc prints the same lines from the finished database (`fhc.dbdump text`), so
-- comparing the two sorted files checks every word of the format.
module Canon (canon) where

import Data.ByteString.Builder
import Data.List (elemIndex, partition)
import qualified Data.List.NonEmpty as NE
import Data.Maybe
import Data.Word
import System.IO

import GHC.Builtin.Names (gHC_PRIM)
import GHC.Builtin.Types
import GHC.Builtin.Types.Prim
import GHC.Builtin.Utils (ghcPrimExports)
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
import GHC.Types.SrcLoc
import GHC.Types.TyThing
import GHC.Types.Unique.DSet
import GHC.Types.Var
import GHC.Types.Var.Env
import GHC.Unit
import GHC.Unit.Module.ModDetails
import GHC.Unit.Module.ModIface

import Compat
import Load
import Reps

canon :: Handle -> FamInstEnvs -> [Loaded] -> [TyThing] -> IO ()
canon h envs loaded things = do
  hSetBinaryMode h True
  hSetBuffering h (BlockBuffering (Just 1048576))
  let ifaces = mkModuleEnv [(lModule l, lIface l) | l <- loaded]
      line b = hPutBuilder h (b <> "\n")
  mapM_ (mapM_ line . entity envs ifaces) things
  mapM_ (mapM_ line . moduleLines) loaded

-- ---------------------------------------------------------------------------------------------
-- Names

fs :: FastString -> Builder
fs = byteString . bytesFS

-- | A name and what kind of thing it is, unique in the whole closure.
piece :: Piece -> Builder
piece (Piece n source ns) = kind <> "/" <> maybe "?" modul (nameModule_maybe n) <> "." <> fs source
  -- Fields of one name in one module differ only by constructor.
  <> (if ns == 4 then "@" <> fs (mangledText (nameOccName n)) else "")
  where kind = case ns of { 1 -> "v"; 2 -> "d"; 3 -> "t"; _ -> "f" }

-- | The name of anything but a field.
name :: Name -> Builder
name n = piece (Piece n (occNameFS (nameOccName n)) (space (nameOccName n)))

label :: FieldLabel -> Builder
label l = piece (Piece (flSelector l) (labelText l) 4)

modul :: Module -> Builder
modul m = stringUtf8 (unitString (moduleUnit m)) <> ":" <> fs (moduleNameFS (moduleName m))

list :: (a -> Builder) -> [a] -> Builder
list f xs = "[" <> mconcat [if i == 0 then f x else "," <> f x | (i, x) <- zip [0 :: Int ..] xs] <> "]"

num :: Integral a => a -> Builder
num = integerDec . fromIntegral

-- ---------------------------------------------------------------------------------------------
-- Types

data Env = Env !(VarEnv Builder) !Int

env0 :: [TyVar] -> Env
env0 vs = Env (mkVarEnv [(v, "p" <> num i) | (v, i) <- zip vs [0 :: Int ..]]) 0

ty :: Env -> Type -> Builder
ty env@(Env vars depth) t = case t of
  TyVarTy v -> fromMaybe "?" (lookupVarEnv vars v)
  AppTy f a -> "(@ " <> ty env f <> " " <> ty env a <> ")"
  LitTy (NumTyLit n) -> "#" <> num n
  LitTy (StrTyLit s) -> "\"" <> fs s <> "\""
  LitTy (CharTyLit c) -> "'" <> num (fromEnum c) <> "'"
  CastTy t' _ -> ty env t'
  CoercionTy _ -> "coercion"
  FunTy af m a r
    | isInvisibleFunArg af -> "(=> " <> ty env a <> " " <> ty env r <> ")"
    | isManyTy m -> "(-> " <> ty env a <> " " <> ty env r <> ")"
    | otherwise -> "(-> " <> ty env a <> " " <> ty env r <> " " <> ty env m <> ")"
  ForAllTy {} ->
    let (bs, body) = outer t
        inner = Env (extendVarEnvList vars [(binderVar b, "b" <> num depth <> "." <> num i) | (b, i) <- zip bs [0 :: Int ..]]) (depth + 1)
    in "(forall " <> binders inner [(binderVar b, seen (binderFlag b), 0) | b <- bs] <> " " <> ty inner body <> ")"
  TyConApp tc args
    | tc == tYPETyCon, [r] <- args, isLiftedRuntimeRep r -> name (getName liftedTypeKindTyCon)
    | tc == cONSTRAINTTyCon, [r] <- args, isLiftedRuntimeRep r -> name (getName constraintKindTyCon)
    | tc == fUNTyCon, [m, _, _, a, r] <- args -> "(-> " <> ty env a <> " " <> ty env r <> (if isManyTy m then "" else " " <> ty env m) <> ")"
    | tc == fUNTyCon -> con tc (drop 3 args)
    | isTypeSynonymTyCon tc || isFamilyTyCon tc ->
        let (now, over) = splitAt (tyConArity tc) args
            later = drop (length (filterOutInvisibleTypes tc now)) (filterOutInvisibleTypes tc (now ++ over))
        in foldl (\f a -> "(@ " <> f <> " " <> ty env a <> ")") (con tc (filterOutInvisibleTypes tc now)) later
    | otherwise -> con tc (filterOutInvisibleTypes tc args)
  where
    con tc [] = name (getName tc)
    con tc as = "(" <> name (getName tc) <> mconcat [" " <> ty env a | a <- as] <> ")"

outer :: Type -> ([ForAllTyBinder], Type)
outer = \case
  ForAllTy b r -> let (bs, body) = outer r in (b : bs, body)
  CastTy r _ -> outer r
  r -> ([], r)

seen :: ForAllTyFlag -> Int
seen = \case { Inferred -> 0; Specified -> 1; Required -> 2 }

-- | Each binder as `name:visibility:role:kind`.
binders :: Env -> [(TyVar, Int, Int)] -> Builder
binders env = list (\(v, vis, role) -> fs (occNameFS (getOccName v)) <> ":" <> num vis <> ":" <> num role <> ":" <> ty env (tyVarKind v))

tys :: Env -> [Type] -> Builder
tys env = list (ty env)

codes :: [Word32] -> Builder
codes = list num

-- ---------------------------------------------------------------------------------------------
-- Entities

entity :: FamInstEnvs -> ModuleEnv ModIface -> TyThing -> [Builder]
entity envs ifaces thing = case thing of
  AnId x -> [common (idParent x) <> ident envs x]
  ATyCon tc -> (common (getName . classTyCon <$> (tyConAssoc_maybe tc >>= tyConClass_maybe)) <> tycon tc)
               : maybe [] (\c -> [clas c]) (tyConClass_maybe tc) ++ closed tc
  AConLike (RealDataCon dc) -> [common (Just (getName (named (dataConTyCon dc)))) <> datacon dc]
  AConLike (PatSynCon ps) -> [common Nothing <> patsyn ps]
  ACoAxiom _ -> ["axiom " <> name n]
  where
    n = getName thing
    occ = nameOccName n
    iface = lookupModuleEnv ifaces (nameModule n)
    self | AnId x <- thing, Just l <- selectorField x = label l
         | otherwise = name n
    common parent = "ent " <> self <> " of=" <> maybe "-" name parent <> " fixity=" <> fixity <> " warn=" <> warning
      <> " symbol=" <> fs (mangledText occ) <> " "
    fixity = case iface >>= \f -> mi_fix_fn (mi_final_exts f) occ of
      Nothing -> "-"
      Just (Fixity _ p d) -> num p <> (case d of { InfixL -> "l"; InfixR -> "r"; InfixN -> "n" })
    warning = maybe "-" (stringUtf8 . concatMap oneLine) (iface >>= \f -> declarationWarning f occ)
    oneLine c = if c == '\n' then "\\n" else [c]

-- | The type a user knows a representation type by.
named :: TyCon -> TyCon
named tc = maybe tc fst (tyConFamInst_maybe tc)

idParent :: Id -> Maybe Name
idParent x = case idDetails x of
  RecSelId { sel_tycon = RecSelData tc } -> Just (getName (named tc))
  RecSelId { sel_tycon = RecSelPatSyn ps } -> Just (getName ps)
  _ -> getName <$> methodClass x

ident :: FamInstEnvs -> Id -> Builder
ident envs x = "id " <> binders env [(binderVar b, seen (binderFlag b), 0) | b <- bs] <> " " <> ty env body
  <> " | " <> flavour <> " | " <> codes (argReps envs (idArity x) (idType x)) <> " " <> own
  where
    (bs, body) = outer (idType x)
    env = env0 (map binderVar bs)
    occ = occNameString (getOccName x)
    own = case kindReps (typeKind (idType x)) of { Just [r] -> num (repCode r); Just [] -> "10"; Just _ -> "11"; Nothing -> "0" }
    flavour :: Builder
    flavour = case idDetails x of
      RecSelId { sel_tycon = p, sel_naughty = naughty } | Just fl <- selectorField x ->
        let has c = flSelector fl `elem` map flSelector (conLikeFieldLabels c)
            cs = case p of { RecSelData tc -> map RealDataCon (tyConDataCons tc); RecSelPatSyn ps -> [PatSynCon ps] }
        in "selector " <> list (name . getName) (filter has cs)
             <> (case flHasFieldSelector fl of { FieldSelectors -> ""; NoFieldSelectors -> " hidden" }) <> (if naughty then " naughty" else "")
      _ | Just c <- methodClass x -> "method " <> num (fromMaybe 0 (elemIndex x (classMethods c)))
      DFunId _ -> "dfun"
      PrimOpId _ _ -> "primop"
      FCallId _ -> "foreign"
      _ | take 3 occ == "$dm" -> "default"
        | hasNoCode x -> "nocode"
        | take 2 occ `elem` ["$m", "$b"] -> "pattern"
        | otherwise -> "plain"

tycon :: TyCon -> Builder
tycon tc = "tycon " <> flavour <> " " <> tele <> " " <> num (length (filter isVisibleTyConBinder (tyConBinders tc)))
  <> " :: " <> ty env kind <> " cons=" <> list (name . getName) (tyConDataCons tc) <> " rhs=" <> rhs
  <> " flags=" <> flags <> " rep=" <> rep <> instanceOf <> injective
  where
    (env, tele) = parameters tc
    kind = tyConResKind tc
    flavour :: Builder
    flavour
      | isUnboxedTupleTyCon tc = "unboxed-tuple"
      | isUnboxedSumTyCon tc = "unboxed-sum"
      | isClassTyCon tc = "class"
      | isBasicKind tc = "primitive"
      | isTypeSynonymTyCon tc = "synonym"
      | isJust (tyConFamInst_maybe tc) = "data-instance"
      | isDataFamilyTyCon tc = "data-family"
      | isJust (isBuiltInSynFamTyCon_maybe tc) = "builtin-family"
      | isOpenTypeFamilyTyCon tc = "open-family"
      | isTypeFamilyTyCon tc = "closed-family"
      | isPrimTyCon tc = "primitive"
      | isNewTyCon tc = "newtype"
      | isAbstractTyCon tc = "abstract"
      | otherwise = "data"
    rhs | isBasicKind tc = "-"
        | Just (_, t) <- synTyConDefn_maybe tc = ty env t
        | isNewTyCon tc = ty env (snd (newTyConRhs tc))
        | otherwise = "-"
    unlifted = isUnboxedTupleTyCon tc || isUnboxedSumTyCon tc || isUnlifted kind
    flags = mconcat $ [f | (True, f) <-
      [ (isGadtSyntaxTyCon tc, "g"), (not (null (tyConDataCons tc)) && all (null . dataConRepArgTys) (tyConDataCons tc), "e")
      , (unlifted, "u"), (isClassTyCon tc || constraint kind, "c")
      , (isJust (tyConFamInst_maybe tc) && isNewTyCon tc, "n"), (or injectivity, "i") ]] ++ ["."]
    constraint k = maybe False ((== cONSTRAINTTyCon) . fst) (splitTyConApp_maybe k)
    rep | isUnboxedTupleTyCon tc || isUnboxedSumTyCon tc = "11"
        | otherwise = case kindReps kind of { Just [r] -> num (repCode r); Just [] -> "10"; Just _ -> "11"; Nothing -> "0" }
    instanceOf = case tyConFamInst_maybe tc of
      Just (f, ts) -> " instance " <> name (getName f) <> " " <> tys env (filterOutInvisibleTypes f ts)
      Nothing -> ""
    injectivity = case tyConInjectivityInfo tc of { Injective is | isFamilyTyCon tc -> is; _ -> [] }
    injective | or injectivity = " injective " <> list (\b -> if b then "1" else "0") (ordered tc injectivity)
              | otherwise = ""

-- | A type constructor's scope and binders, visible ones first.
parameters :: TyCon -> (Env, Builder)
parameters tc = (env, binders env [(binderVar b, vis b, role r) | (b, r) <- both])
  where
    both = ordered tc (zip (tyConBinders tc) (tyConRoles tc ++ repeat Nominal))
    env = env0 (map (binderVar . fst) both)
    vis b = case binderFlag b of { NamedTCB f -> seen f; _ -> 2 }
    role = \case { Nominal -> 1; Representational -> 2; Phantom -> 3 }

clas :: Class -> Builder
clas c = "class " <> name (getName c) <> " supers=" <> tys env (classSCTheta c)
  <> " methods=" <> list method (classOpItems c)
  <> " fundeps=" <> list (\(xs, ys) -> list at xs <> ">" <> list at ys) (snd (classTvsFds c))
  <> " types=" <> list assoc (classATItems c)
  <> " dict=" <> list (name . getName) (tyConDataCons tc) <> " minimal=" <> formula (classMinimalDef c)
  <> (if isNewTyCon tc then " newtype" else "")
  where
    tc = classTyCon c
    (env, _) = parameters tc
    at v = num (fromMaybe (-1) (elemIndex v (ordered tc (binderVars (tyConBinders tc)))))
    method (x, d) = name (getName x) <> case d of
      Nothing -> ""
      Just (n, VanillaDM) -> "=" <> name n
      Just (n, GenericDM _) -> "=>" <> name n
    assoc (ATI f d) = name (getName f) <> case d of
      Nothing -> ""
      Just (t, _) -> let (e, bs) = parameters f in "=" <> bs <> ty e t
    formula = \case
      Var n -> name n
      Parens f -> formula (unLoc f)
      And [] -> "-"
      And xs -> "(and" <> mconcat [" " <> formula (unLoc x) | x <- xs] <> ")"
      Or xs -> "(or" <> mconcat [" " <> formula (unLoc x) | x <- xs] <> ")"

datacon :: DataCon -> Builder
datacon dc = "datacon " <> name (getName tc) <> " " <> num (dataConTag dc) <> " " <> binders env [(v, 0, 0) | v <- univs ++ exs]
  <> " " <> num (length univs) <> "+" <> num (length exs)
  <> " eqs=" <> list (\q -> let (v, t) = eqSpecPair q in num (fromMaybe (-1) (elemIndex v univs)) <> "~" <> ty env t) eqs
  <> " context=" <> tys env theta <> " fields=" <> tys env (map scaledThing args)
  <> " labels=" <> list label (dataConFieldLabels dc)
  <> " strict=" <> list (\case { HsLazy -> "0"; _ -> "1" }) bangs
  <> " holds=" <> codes (concatMap (repsOf . scaledThing) (drop (length eqs) (dataConRepArgTys dc)))
  <> " how=" <> list (uncurry how) (zip (map scaledThing args) bangs)
  <> " user=" <> binders uenv [(binderVar b, seen (binderFlag b), 0) | b <- ubs] <> " " <> ty uenv body
  <> " flags=" <> flags
  where
    tc = dataConTyCon dc
    (univs0, exs, eqs, theta, args, _) = dataConFullSig dc
    univs = ordered tc univs0
    env = env0 (univs ++ exs)
    bangs = dataConImplBangs dc
    (ubs, body) = outer (dataConNonlinearType dc)
    uenv = env0 (map binderVar ubs)
    flags = mconcat $ [f | (True, f) <-
      [ (isJust (dataConWrapId_maybe dc), "w"), (dataConIsInfix dc, "i"), (isNewTyCon tc, "n"), (isClassTyCon tc, "c") ]] ++ ["."]
    how :: Type -> HsImplBang -> Builder
    how t = \case
      HsUnpack co -> case splitTyConApp_maybe (maybe t coercionRKind co) of
        Just (c, as) | [d] <- tyConDataCons c ->
          "(" <> name (getName d) <> mconcat [" " <> how (scaledThing a) b | (a, b) <- zip (dataConInstOrigArgTys d as) (dataConImplBangs d)] <> ")"
        _ -> "sum"
      _ | Just (c, as) <- splitTyConApp_maybe t, isUnboxedTupleTyCon c ->
            "(#" <> mconcat [" " <> how a HsLazy | a <- dropRuntimeRepArgs as] <> ")"
        | otherwise -> "."

patsyn :: PatSyn -> Builder
patsyn ps = "pattern " <> binders env ([(binderVar b, inferred b, 0) | b <- patSynUnivTyVarBinders ps ++ patSynExTyVarBinders ps])
  <> " " <> num (length univs) <> "+" <> num (length exs) <> " required=" <> tys env req <> " provided=" <> tys env prov
  <> " args=" <> tys env (map scaledThing args) <> " result=" <> ty env res
  <> " labels=" <> list label (patSynFieldLabels ps)
  <> " matcher=" <> name matcher <> (if void then "!" else "")
  <> " builder=" <> (case patSynBuilder ps of { Nothing -> "-"; Just (b, _, v) -> name b <> (if v then "!" else "") })
  <> (if patSynIsInfix ps then " infix" else "")
  where
    (univs, req, exs, prov, args, res) = patSynSig ps
    env = env0 (univs ++ exs)
    (matcher, _, void) = patSynMatcher ps
    inferred b = case binderFlag b of { InferredSpec -> 0; SpecifiedSpec -> 1 }

-- ---------------------------------------------------------------------------------------------
-- Instances and equations

-- | The kinds given to invisible arguments, unless they are just different variables.
kinds :: Env -> TyCon -> [Type] -> Builder
kinds env tc args
  | length vs == length hidden && sizeVarEnv' vs == length vs = ""
  | otherwise = " kinds=" <> tys env hidden
  where
    hidden = fst (partitionInvisibleTypes tc args)
    vs = mapMaybe getTyVar_maybe hidden
    sizeVarEnv' = length . foldr (\v seen' -> if v `elem` seen' then seen' else v : seen') []

side :: Env -> TyCon -> [Type] -> Builder
side env tc = tys env . map expandTypeSynonyms . filterOutInvisibleTypes tc

inst :: Module -> ClsInst -> Builder
inst m i = "inst " <> modul m <> " " <> name (getName (classTyCon cls)) <> " " <> name (getName (instanceDFunId i)) <> " "
  <> binders env [(v, 1, 0) | v <- tvs] <> " " <> side env (classTyCon cls) args <> " context=" <> tys env theta
  <> kinds env (classTyCon cls) args <> mode <> orphan (isOrphan (is_orphan i))
  where
    (tvs, theta, cls, args) = tcSplitDFunTy (idType (instanceDFunId i))
    env = env0 tvs
    mode = case overlapMode (is_flag i) of
      NoOverlap _ -> ""; Overlappable _ -> " overlappable"; Overlapping _ -> " overlapping"; Overlaps _ -> " overlaps"; _ -> " incoherent"

orphan :: Bool -> Builder
orphan b = if b then " orphan" else ""

famInst :: Module -> FamInst -> Builder
famInst m i = case fi_flavor i of
  DataFamilyInst tc | Just (f, args) <- tyConFamInst_maybe tc ->
    let vs = binderVars (tyConBinders tc)
        env = env0 vs
    in "data " <> modul m <> " " <> name (getName f) <> " " <> binders env [(v, 0, 0) | v <- vs] <> " " <> side env f args
         <> " = " <> ty env (mkTyConApp tc (mkTyVarTys vs)) <> kinds env f args <> orphan (isOrphanFamily i)
  _ -> let ax = famInstAxiom i in branch "type" m (coAxiomTyCon ax) (coAxiomSingleBranch ax) <> orphan (isOrphanFamily i)

branch :: Builder -> Module -> TyCon -> CoAxBranch -> Builder
branch what m f b = what <> " " <> modul m <> " " <> name (getName f) <> " " <> binders env [(v, 0, 0) | v <- cab_tvs b]
  <> " " <> side env f (cab_lhs b) <> " = " <> ty env (cab_rhs b) <> kinds env f (cab_lhs b)
  where env = env0 (cab_tvs b)

closed :: TyCon -> [Builder]
closed tc = case isClosedSynFamilyTyConWithAxiom_maybe tc of
  Nothing -> []
  Just ax ->
    let bs = fromBranches (coAxiomBranches ax)
    in [ branch ("closed" <> num i) (nameModule (getName tc)) tc b
           <> (case [k | (k, a) <- zip [0 :: Int ..] before, not (compatibleBranches a b)] of { [] -> ""; ks -> " after=" <> list num ks })
       | (i, b, before) <- zip3 [0 :: Int ..] bs (NE.toList (NE.inits bs)) ]

-- ---------------------------------------------------------------------------------------------
-- Modules

moduleLines :: Loaded -> [Builder]
moduleLines l =
  concatMap exports (if m == gHC_PRIM then ghcPrimExports else md_exports d)
  ++ map (inst m) (instEnvElts (md_insts d)) ++ map (famInst m) (md_fam_insts d)
  ++ [ "complete " <> list (name . getName) (uniqDSetToList (cmConLikes c)) <> maybe "" ((" " <>) . name . getName) (cmResultTyCon c)
     | c <- md_complete_matches d ]
  where
    m = lModule l
    d = lDetails l
    exports a = case pieces a of
      (Nothing, ps) -> map (export Nothing) ps
      (Just p, ps) -> let (own, others) = partition ((== p) . pName) ps in map (export Nothing) own ++ map (export (Just p)) others
    export p x = "export " <> modul m <> " " <> piece x <> maybe "" ((" of=" <>) . name) p
