{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE OverloadedStrings #-}
-- | Stage `solve`: the constraints that the type checker leaves for the end of a module, and what GHC's solver makes of them.
--
-- For this, a group of declarations is type checked a first time as soon as it is renamed, and `simplifyTop` solves its constraints. What it gets is
-- written before that, because solving fills in variables. Its results are written as the last zonking leaves them.
-- `out/hi-tool solve` gives our solver the same constraints.
module Solve (writeSolved) where

import Control.Monad
import Data.IORef
import qualified GHC.Data.Strict as Strict

import GHC.Core.InstEnv ()
import GHC.Core.Predicate (EqRel (..))
import GHC.Core.TyCo.Rep (Coercion (HoleCo))
import GHC.Data.Bag
import GHC.Driver.Session
import GHC.Hs (HsGroup)
import GHC.Hs.Extension (GhcRn)
import GHC.Tc.Module (tcTopSrcDecls)
import GHC.Tc.Solver
import GHC.Tc.Types hiding (Env)
import GHC.Tc.Types.Constraint
import GHC.Tc.Types.Evidence
import GHC.Tc.Types.Origin
import GHC.Tc.Utils.Monad hiding (Env)
import GHC.Tc.Utils.TcType
import GHC.Tc.Zonk.Env (initZonkEnv, runZonkBndrT, ZonkFlexi (DefaultFlexi))
import GHC.Tc.Zonk.Type (zonkCoToCo, zonkEvBinds, zonkTcTypeToTypeX)
import GHC.Types.Basic (TypeOrKind (..))
import GHC.Types.SrcLoc
import GHC.Types.Unique.Set (nonDetEltsUniqSet)
import GHC.Types.Var (varType)
import GHC.Unit.Module.Imported ()
import GHC.Utils.Outputable (ppr, showSDocUnsafe)
import GHC.Hs.Type (HsIPName (..))

import Core
import Group
import Out
import Syntax

-- | Writes the file for a group of declarations, given with the environment in which GHC will check it again, unless the group is wrong.
writeSolved :: FilePath -> TcGblEnv -> HsGroup GhcRn -> TcM ()
writeSolved path outer group = trial outer $ \errors -> do
  (envs@(gbl, _), wanted_) <- captureTopConstraints (tcTopSrcDecls group)
  flags <- getDynFlags
  tree <- liftIO newTree
  let e = (env tree) { live = True, home = Just (tcg_mod gbl), reach = -1 }
      t = tree { env = e }
      implications = implicationsOf wanted_
  liftIO $ do
    environment e flags gbl
    w e "\nwanted" >> wanted t wanted_
    wiredIn e
    settle e
  openTypes <- liftIO $ metas e
  openCos <- liftIO $ holes e
  before <- liftIO uniqueCounter
  top <- tryM $ restoreEnvs envs $ simplifyTop wanted_
  after <- liftIO uniqueCounter
  bad <- failed errors
  liftIO $ w e "\nsolved" >> b_ e (not bad && either (const False) (const True) top) >> word (out e) (after - before)
  let own = case top of { Right b -> b; Left _ -> emptyBag }
      bindings b = initZonkEnv DefaultFlexi (runZonkBndrT (zonkEvBinds b) return) >>= liftIO . evidence t . bagToList
  unless bad $ do
    liftIO $ w e "\nbinds" >> n_ e (1 + length implications)
    bindings own
    forM_ implications $ \i -> liftIO (contents (ic_binds i)) >>= bindings
    liftIO $ w e "\nmetas" >> n_ e (length openTypes)
    forM_ openTypes $ \(i, v) -> initZonkEnv DefaultFlexi (zonkTcTypeToTypeX (mkTyVarTy v)) >>= \x -> liftIO (n_ e i >> ty e x)
    liftIO $ w e "\nholes" >> n_ e (length openCos)
    forM_ openCos $ \(i, h) -> initZonkEnv DefaultFlexi (zonkCoToCo (HoleCo h)) >>= \x -> liftIO (n_ e i >> co e x)
  liftIO $ save t path "solve"

-- | Evidence bindings, and the types of their variables, which may have changed since the variables were written.
evidence :: Tree -> [EvBind] -> IO ()
evidence t bs = do
  let e = env t
  line (out e)
  tree_ t (EvBinds (listToBag bs))
  each e (ty e . varType . eb_lhs) bs

contents :: EvBindsVar -> IO (Bag EvBind)
contents = \case
  EvBindsVar { ebv_binds = r } -> evBindMapBinds <$> readIORef r
  CoEvBindsVar {} -> return emptyBag

-- | All implications, each before those inside of it.
implicationsOf :: WantedConstraints -> [Implication]
implicationsOf x = concat [ i : implicationsOf (ic_wanted i) | i <- bagToList (wc_impl x) ]

-- ---- What the solver gets ----

wanted :: Tree -> WantedConstraints -> IO ()
wanted t (WC simple inner errors) = do
  let e = env t
  each e (ct e) (bagToList simple)
  each e (implication t) (bagToList inner)
  n_ e (length errors)

ct :: Env -> Ct -> IO ()
ct e x = line (out e) >> case x of
  CDictCan (DictCt v c ts fuel) -> w e "Dict" >> ev e v >> class_ e c >> each e (ty e) ts >> n_ e fuel
  CIrredCan (IrredCt v r) -> w e "Irred" >> ev e v >> reason r
  CEqCan (EqCt v l r rel) -> w e "Eq" >> ev e v >> lhs l >> ty e r >> b_ e (rel == ReprEq)
  CQuantCan (QCI v tvs p fuel) -> w e "Quant" >> ev e v >> each e (var e) tvs >> ty e p >> n_ e fuel
  CNonCanonical v -> w e "NonCanonical" >> ev e v
  where
    lhs = \case
      TyVarLHS v -> w e "TyVar" >> var e v
      TyFamLHS tc ts -> w e "TyFam" >> tycon e tc >> each e (ty e) ts
    reason = \case
      IrredShapeReason -> w e "Shape"
      NonCanonicalReason r -> w e "NonCanonical" >> n_ e (bitsOf r)
      ReprEqReason -> w e "ReprEq"
      ShapeMismatchReason -> w e "ShapeMismatch"
      AbstractTyConReason -> w e "AbstractTyCon"
      PluginReason -> w e "Plugin"
    bitsOf r = sum [ b | (p, b) <- zip problems (iterate (* 2) 1), r `cterHasProblem` p ]
    problems = [cteImpredicative, cteTypeFamily, cteInsolubleOccurs, cteSolubleOccurs, cteCoercionHole, cteConcrete, cteSkolemEscape]

ev :: Env -> CtEvidence -> IO ()
ev e = \case
  CtGiven p v l -> w e "Given" >> ty e p >> var e v >> loc e l
  CtWanted p d l (RewriterSet r) -> do
    w e "Wanted" >> ty e p
    case d of
      EvVarDest v -> w e "Var" >> var e v
      HoleDest h -> w e "Hole" >> co e (HoleCo h)
    loc e l
    each e (co e . HoleCo) (nonDetEltsUniqSet r)

implication :: Tree -> Implication -> IO ()
implication t i = do
  let e = env t
  line (out e)
  level_ e (ic_tclvl i)
  info e (ic_info i)
  each e (var e) (ic_skols i)
  each e (var e) (ic_given i)
  w e (case ic_given_eqs i of NoGivenEqs -> "No"; LocalGivenEqs -> "Local"; MaybeGivenEqs -> "Maybe")
  b_ e (ic_warn_inaccessible i)
  locEnv e (ic_env i)
  case ic_binds i of
    EvBindsVar u r vs -> do
      w e "Binds" >> unique (out e) u
      readIORef r >>= evidence t . bagToList . evBindMapBinds
      readIORef vs >>= vars_ e
    CoEvBindsVar u vs -> w e "Coercions" >> unique (out e) u >> readIORef vs >>= vars_ e
  vars_ e (ic_need_inner i)
  vars_ e (ic_need_outer i)
  case ic_status i of
    IC_Solved dead -> w e "Solved" >> each e (var e) dead
    IC_Insoluble -> w e "Insoluble"
    IC_BadTelescope -> w e "BadTelescope"
    IC_Unsolved -> w e "Unsolved"
  wanted t (ic_wanted i)
  where vars_ e = each e (var e) . nonDetEltsUniqSet

level_ :: Env -> TcLevel -> IO ()
level_ e (TcLevel l) = n_ e l

locEnv :: Env -> CtLocEnv -> IO ()
locEnv e x = do
  place (out e) (RealSrcSpan (getCtLocEnvLoc x) Strict.Nothing)
  level_ e (getCtLocEnvLvl x)
  b_ e (ctLocEnvInGeneratedCode x)

loc :: Env -> CtLoc -> IO ()
loc e l = do
  origin e (ctl_origin l)
  locEnv e (ctl_env l)
  kindOrType e (ctl_t_or_k l)
  n_ e (read (showSDocUnsafe (ppr (ctl_depth l))))

kindOrType :: Env -> Maybe TypeOrKind -> IO ()
kindOrType e = w e . \case
  Nothing -> "Unknown"
  Just TypeLevel -> "TypeLevel"
  Just KindLevel -> "KindLevel"

-- | The origins that the solver looks at. Of the others only the text for call stacks.
origin :: Env -> CtOrigin -> IO ()
origin e = \case
  GivenOrigin i -> w e "Given" >> info e i
  GivenSCOrigin i d b -> w e "GivenSC" >> info e i >> n_ e d >> b_ e b
  OccurrenceOf n -> w e "OccurrenceOf" >> nameOf e n
  IPOccOrigin (HsIPName n) -> w e "IPOcc" >> str e n
  TypeEqOrigin _ _ _ v -> w e "TypeEq" >> b_ e v
  KindEqOrigin a b o l -> w e "KindEq" >> ty e a >> ty e b >> origin e o >> kindOrType e l
  ScOrigin q n -> w e "Sc" >> quantified e q >> b_ e (case n of NakedSc -> True; NotNakedSc -> False)
  FunDepOrigin1 p o _ p' o' _ -> w e "FunDep1" >> ty e p >> origin e o >> ty e p' >> origin e o'
  FunDepOrigin2 p o p' _ -> w e "FunDep2" >> ty e p >> origin e o >> ty e p'
  InjTFOrigin1 p o _ p' o' _ -> w e "InjTF1" >> ty e p >> origin e o >> ty e p' >> origin e o'
  WantedSuperclassOrigin p o -> w e "WantedSuperclass" >> ty e p >> origin e o
  CycleBreakerOrigin o -> w e "CycleBreaker" >> origin e o
  o -> w e "Other" >> str e (callStackOriginFS o)

quantified :: Env -> ClsInstOrQC -> IO ()
quantified e = \case
  IsClsInst -> b_ e False
  IsQC o -> b_ e True >> origin e o

info :: Env -> SkolemInfoAnon -> IO ()
info e = \case
  SigSkol (FunSigCtxt _ (WantRRC _)) _ _ -> w e "Reported"
  SigSkol (ExprSigCtxt (WantRRC _)) _ _ -> w e "Reported"
  InstSkol q s -> w e "Inst" >> quantified e q >> case s of
    PS_TyFam tc -> tycon e tc >> n_ e 0 >> n_ e 0
    PS_Vanilla vs n -> n_ e 0 >> each e (var e) vs >> n_ e n
  ForAllSkol _ -> w e "ForAll"
  _ -> w e "Other"
