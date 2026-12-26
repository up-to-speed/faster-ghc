{-# LANGUAGE CPP #-}
{-# LANGUAGE LambdaCase #-}
{-# OPTIONS_GHC -O1 #-}
-- | Has GHC reduce a closed type family on closed types in one step, whatever number of steps it takes, and with a proof of one node.
--
-- GHC proves each step. To find the 300th type in a list with
--
-- > type family Position f fs where
-- >   Position f (f : fs) = 0
-- >   Position f (g : fs) = 1 + Position f fs
--
-- it makes a coercion of 300 parts, each of them with what is left of the list. A module that looks up a thousand types in such a list has
-- tens of millions of nodes in its coercions. Type checking makes them, every later pass walks through them, and nothing is left of them in
-- the object file or, without optimization, in the interface.
--
-- GHC knows families that a function reduces in one step: those for arithmetic (`BuiltInSynFamTyCon`). So whenever an interface mentions a
-- closed family that qualifies, GHC gets one of that kind in its place, with the same name. `hsc_type_env_vars` makes that possible: GHC
-- asks there first what a name in an interface stands for.
--
-- Only families qualify whose results are numbers, lists, truth values and the like. Where a result is the type of a value, later passes
-- look at it too, in a way that doesn't work for families of the other kind.
module Families
#if __GLASGOW_HASKELL__ == 908
  (Families, newFamilies, withFamilies) where

import Control.Concurrent.MVar (readMVar)
import Data.IORef
import System.IO.Unsafe (unsafePerformIO)

import GHC.Core.Coercion.Axiom
import GHC.Core.FamInstEnv (emptyFamInstEnvs, reduceTyFamApp_maybe)
import GHC.Core.Reduction (Reduction (..))
import GHC.Core.TyCo.Compare (eqType)
import GHC.Core.TyCo.Rep (Type (..))
import GHC.Core.TyCo.Subst (mkTvSubst)
import GHC.Core.TyCon
import GHC.Core.Type
import GHC.Data.FastString (fsLit)
import GHC.Data.Maybe (MaybeErr (..))
import GHC.Data.Pair
import GHC.Driver.Env (hsc_home_unit)
import GHC.Driver.Env.KnotVars
import GHC.Driver.Env.Types
import GHC.Iface.Load (WhereFrom (..), loadInterface)
import GHC.Tc.Utils.Monad (initIfaceCheck)
import GHC.Types.Name (isTyConName)
import GHC.Types.Name.Cache (NameCache (..))
import GHC.Types.Name.Env
import GHC.Types.Name.Occurrence (nonDetOccEnvElts)
import GHC.Types.TyThing (TyThing (..))
import GHC.Types.TypeEnv (TypeEnv)
import GHC.Types.Var.Env
import GHC.Types.Var.Set
import GHC.Unit.Env (ue_eps)
import GHC.Unit.External (ExternalPackageState (..), eucEPS)
import GHC.Unit.Home (isHomeModule)
import GHC.Unit.Module (Module)
import GHC.Unit.Module.Env
import GHC.Utils.Outputable (text)

-- | By module, what was found so far, or nothing while its interface is being read. This belongs to what was read from interfaces, so forget
-- both together.
type Families = IORef (ModuleEnv (Maybe (IORef TypeEnv)))

newFamilies :: IO Families
newFamilies = newIORef emptyModuleEnv

-- | A session in which interfaces that are read from now on mention such families. If the module that is being compiled is in a loop of
-- imports, or reaches one, that doesn't go for modules of its own unit: GHC has a meaning of its own for them in `hsc_type_env_vars`, and an
-- interface that belongs to an hs-boot file has to be read in another way.
withFamilies :: Families -> Bool -> HscEnv -> HscEnv
withFamilies known loops env = session
  where
    session = env {hsc_type_env_vars = KnotVars modules (\m -> maybe (other m) Just (own m))}
    other m
      | loops, isHomeModule (hsc_home_unit env) m = Nothing
      | otherwise = families known session m
    (modules, own) = case hsc_type_env_vars env of
      KnotVars ms look -> (ms, look)
      NoKnotVars -> ([], const Nothing)

-- | What the types that a module defines are replaced by: most by themselves. GHC asks because it's about to look something up in the module's
-- interface, so reading it now changes nothing.
families :: Families -> HscEnv -> Module -> Maybe (IORef TypeEnv)
families known session m = unsafePerformIO $ do
  there <- readIORef known
  case lookupModuleEnv there m of
    Just found -> pure found
    Nothing -> note Nothing >> initIfaceCheck (text "families") session (loadInterface (text "families") m ImportBySystem) >>= \case
      Failed _ -> pure Nothing
      Succeeded _ -> do
        things <- eps_PTE <$> eucEPS (ue_eps (hsc_unit_env session))
        names <- maybe [] nonDetOccEnvElts . (`lookupModuleEnv` m) <$> readMVar (nsNames (hsc_NC session))
        found <- newIORef (mkNameEnv [(n, quick thing) | n <- names, isTyConName n, Just thing <- [lookupNameEnv things n]])
        note (Just found)
        pure (Just found)
  where note found = modifyIORef' known (\e -> extendModuleEnv e m found)

quick :: TyThing -> TyThing
quick = \case
  ATyCon family | Just axiom <- isClosedSynFamilyTyConWithAxiom_maybe family, NotInjective <- tyConInjectivityInfo family, isData (tyConResKind family) ->
    ATyCon (inOneStep family axiom)
  thing -> thing
  where
    isData kind = case coreFullView kind of
      k@(TyConApp _ _) -> not (isTYPEorCONSTRAINT k)
      _ -> False

-- | A family that reduces like this one.
inOneStep :: TyCon -> CoAxiom Branched -> TyCon
inOneStep family axiom = new
  where
    new = mkFamilyTyCon (tyConName family) (tyConBinders family) (tyConResKind family) (tyConFamilyResVar_maybe family)
      (BuiltInSynFamTyCon trivialBuiltInFamily {sfMatchFam = reduce}) Nothing NotInjective
    self = Self family (branchesOf axiom)
    reduce types
      | all isPlain types, Done _ result <- apply self mostSteps (map Ready types) = Just (rule [] (const (Just (Pair (mkTyConApp new types) result))), [], result)
      -- One step, as GHC takes it. The variables in the types may get other types later, and then the proof is about those.
      | Just result <- step types = Just (rule (map (const Nominal) types) (\es -> Pair (mkTyConApp new (map pFst es)) <$> step (map pSnd es)), types, result)
      | otherwise = Nothing
    step types = (\(Reduction _ result) -> result) <$> reduceTyFamApp_maybe emptyFamInstEnvs Nominal family types
    rule roles proves = CoAxiomRule {coaxrName = fsLit "fhc", coaxrAsmpRoles = roles, coaxrRole = Nominal, coaxrProves = proves}

-- | An equation of a family, and the variables on its right-hand side.
data Branch = Branch [Type] Type VarSet

branchesOf :: CoAxiom Branched -> [Branch]
branchesOf axiom = [Branch (cab_lhs b) (cab_rhs b) (tyCoVarsOfType (cab_rhs b)) | b <- fromBranches (coAxiomBranches axiom)]

-- | The family that is being reduced.
data Self = Self TyCon [Branch]

-- | A type without families, and how many more steps may be taken. Or it's better to leave this to GHC.
data Answer = Unknown | Done !Int Type

-- | Whatever takes more steps is left to GHC, which reports families that never end.
mostSteps :: Int
mostSteps = 20000

-- | An argument: a plain type, or one with families that are reduced only when something needs to know more of it. The substitution
-- gives plain types.
data Argument = Ready Type | Waiting Int Subst Type

-- | Whether a type has neither variables nor families, nor anything else that makes matching difficult.
isPlain :: Type -> Bool
isPlain ty = noFreeVarsOfType ty && isSimple ty

-- | The same, but variables are fine: they stand for plain types.
isSimple :: Type -> Bool
isSimple = \case
  TyVarTy _ -> True
  LitTy _ -> True
  TyConApp c types -> not (isTypeFamilyTyCon c) && (not (isTypeSynonymTyCon c) || isFamFreeTyCon c && not (isForgetfulSynTyCon c)) && all isSimple types
  AppTy f a -> isSimple f && isSimple a
  FunTy _ m a b -> isSimple m && isSimple a && isSimple b
  _ -> False

-- | The result of a family. A plain type is apart from a pattern exactly if it doesn't match it, so the first equation that matches is the
-- right one.
apply :: Self -> Int -> [Argument] -> Answer
apply self@(Self _ equations) = go equations
  where
    go [] _ _ = Unknown
    go everything@(Branch patterns result wanted : others) steps arguments
      | steps <= 0 = Unknown
      | otherwise = case match patterns arguments [] of
          Matches found -> enter [v | v <- found, fst v `elemVarSet` wanted] steps []
          Differs -> go others steps arguments
          Unclear -> Unknown
          Needs i -> case break (isIt i) arguments of
            (before, Waiting _ with ty : after) | Done left ty' <- normal self steps with ty -> go everything left (before ++ Ready ty' : after)
            _ -> Unknown
      where
        enter [] left ready
          | length ready == sizeVarSet wanted = normal self (left - 1) (mkTvSubst emptyInScopeSet (mkVarEnv ready)) result
          | otherwise = Unknown
        enter ((v, Ready ty) : more) left ready = enter more left ((v, ty) : ready)
        enter ((v, Waiting _ with ty) : more) left ready = case normal self left with ty of
          Done left' ty' -> enter more left' ((v, coreFullView ty') : ready)
          Unknown -> Unknown
    isIt i = \case Waiting j _ _ -> i == j; Ready _ -> False

-- | Reduces all families in the right-hand side of an equation.
normal :: Self -> Int -> Subst -> Type -> Answer
normal self@(Self family _) steps with ty
  | isSimple ty = Done steps (substTy with ty)
  | Just ty' <- rewriterView ty = normal self steps with ty'
  | TyConApp c types <- ty = case () of
      _ | not (isTypeFamilyTyCon c) -> each steps types [] (\left done -> Done left (mkTyConApp c done))
        | length types /= tyConArity c -> Unknown
        | c == family -> apply self steps (arguments types)
        | Just ops <- isBuiltInSynFamTyCon_maybe c -> each steps types [] $ \left done -> case sfMatchFam ops done of
            Just (_, _, result) | isSimple result -> Done (left - 1) result
            _ -> Unknown
        | Just axiom <- isClosedSynFamilyTyConWithAxiom_maybe c -> apply (Self c (branchesOf axiom)) steps (arguments types)
        | otherwise -> Unknown
  | otherwise = Unknown
  where
    arguments types = [if isSimple t then Ready (substTy with t) else Waiting i with t | (i, t) <- zip [0 ..] types]
    each left (t : ts) done continue = case normal self left with t of
      Done left' t' -> each left' ts (t' : done) continue
      Unknown -> Unknown
    each left [] done continue = continue left (reverse done)

-- | What comes of matching an equation. An argument may have to be reduced first.
data Match = Matches [(TyVar, Argument)] | Differs | Unclear | Needs Int

match :: [Type] -> [Argument] -> [(TyVar, Argument)] -> Match
match (p : ps) (a : as) found = case (p, a) of
  (TyVarTy v, Ready ty) -> case lookup v found of
    Nothing -> match ps as ((v, Ready (coreFullView ty)) : found)
    Just (Ready before) | eqType before ty -> match ps as found
                        | otherwise -> Differs
    Just (Waiting i _ _) -> Needs i
  (TyVarTy v, _) | Nothing <- lookup v found -> match ps as ((v, a) : found)
  (_, Waiting i _ _) -> Needs i
  (_, Ready ty) -> case (coreFullView p, coreFullView ty) of
    (LitTy x, LitTy y) | x == y -> match ps as found
                       | otherwise -> Differs
    (LitTy _, TyConApp _ _) -> Differs
    (TyConApp _ _, LitTy _) -> Differs
    (TyConApp c xs, TyConApp d ys)
      | c /= d -> Differs
      | length xs == length ys -> match (xs ++ ps) (map Ready ys ++ as) found
    _ -> Unclear
match [] [] found = Matches found
match _ _ _ = Unclear
#else
  () where
#endif
