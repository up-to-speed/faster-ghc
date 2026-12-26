{-# LANGUAGE OverloadedStrings #-}
-- | Stage `generated`: the code that GHC generates for derived instances, before it is renamed.
--
-- For every data type of a module and every class that GHC can derive by itself this asks GHC whether the type has what the class needs, whatever
-- extensions are on, and has the code generated. For a newtype it also makes the instances that take over those of the type inside.
module Deriv (writeGenerated) where

import Control.Monad
import Control.Monad.Trans.Reader (runReaderT)
import Data.Maybe

import GHC.Builtin.Names
import GHC.Builtin.Names.TH (liftClassName)
import GHC.Core.Class
import GHC.Core.FamInstEnv (FamFlavor (..), FamInst (..))
import GHC.Core.TyCo.FVs (tyCoVarsOfTypeWellScoped)
import GHC.Core.TyCon
import GHC.Core.Type
import GHC.Data.Bag
import qualified GHC.LanguageExtensions as X
import GHC.Tc.Deriv.Generate
import GHC.Tc.Deriv.Utils
import GHC.Tc.Instance.Family (tcGetFamInstEnvs, tcLookupDataFamInst)
import GHC.Tc.Types hiding (Env)
import GHC.Tc.Types.Origin (unkSkol)
import GHC.Tc.Utils.Env (tcLookupClass)
import GHC.Tc.Utils.Monad hiding (Env)
import GHC.Tc.Utils.TcType (tcEqKind)
import GHC.Types.Fixity.Env (FixItem (..))
import GHC.Types.Name
import GHC.Types.TyThing (TyThing (..))
import GHC.Types.Unique.FM (nonDetUFMToList)
import GHC.Types.Var (tyVarKind)

import Core
import Out
import Syntax

-- | A class with its last argument for some type: the other arguments and the type itself, which may lack its last argument.
data Case = Case Class DerivInstTys

writeGenerated :: FilePath -> TcGblEnv -> TcM ()
writeGenerated path g = setGblEnv g $ extended $ do
  tree <- liftIO newTree
  let e = env tree
  liftIO $ do
    mapM_ (near e . ATyCon) (tcg_tcs g)
    w e "module" >> module_ (out e) (tcg_mod g)
    w e "\nfixities" >> each e (\(u, FixItem o f) -> unique (out e) u >> str e (occNameMangledFS o) >> tree_ tree f) (nonDetUFMToList (tcg_fix_env g))
  stock <- found [eqClassName, ordClassName, enumClassName, boundedClassName, ixClassName, showClassName, readClassName, dataClassName, functorClassName
                 , foldableClassName, traversableClassName, liftClassName, genClassName, gen1ClassName]
  others <- found [eqClassName, ordClassName, numClassName, realClassName, integralClassName, semigroupClassName, monoidClassName, isStringClassName
                  , functorClassName, applicativeClassName, monadClassName, monadFixClassName, foldableClassName]
  let own = [ c | tc <- tcg_tcs g, Just c <- [tyConClass_maybe tc], classArity c == 1 ]
      types = [ tc | tc <- tcg_tcs g, usual tc ] ++ [ tc | FamInst { fi_flavor = DataFamilyInst tc } <- tcg_fam_insts g ]
  derived <- concat <$> forM types (\tc -> catMaybes <$> mapM (caseOf tc) stock)
  newtypes <- concat <$> forM (filter isNewTyCon types) (\tc -> catMaybes <$> mapM (caseOf tc) (others ++ own))
  liftIO $ w e "\nstock" >> n_ e (length derived)
  forM_ derived $ \c@(Case cls dit) -> do
    header e c
    status <- runReaderT (checkOriginativeSideConditions dit) (denv cls)
    case status of
      CanDeriveStock how -> do
        let loc = getSrcSpan (dit_rep_tc dit)
        (binds, sigs, aux, used) <- stock_gen_binds how loc dit
        fams <- stock_gen_fam_insts how loc dit
        liftIO $ do
          w e "Stock"
          tree_ tree binds >> tree_ tree sigs
          let more = bagToList (genAuxBinds loc aux)
          tree_ tree (map fst more) >> tree_ tree (map snd more)
          each e (nameOf e) used
          each e (famInstance e) fams
      StockClassError _ -> liftIO $ w e "Error"
      CanDeriveAnyClass -> liftIO $ w e "Anyclass"
      NonDerivableClass -> liftIO $ w e "No"
  liftIO $ w e "\nnewtypes" >> n_ e (length newtypes)
  forM_ newtypes $ \c@(Case cls dit) -> do
    let rep = dit_rep_tc dit
        args = dit_rep_tc_args dit
        inst = mkTyConApp (dit_tc dit) (dit_tc_args dit)
        tvs = tyCoVarsOfTypeWellScoped inst
    header e c
    liftIO $ each e (var e) tvs
    if length args < newTyConEtadArity rep then liftIO (w e "No") else do
      let inner = newTyConInstRhs rep args
          loc = getSrcSpan rep
          (binds, sigs) = gen_Newtype_binds loc cls tvs [inst] inner
      liftIO $ w e "Newtype" >> ty e inner >> tree_ tree binds >> tree_ tree sigs
  liftIO $ save tree path "generated"
  where
    found names = catMaybes <$> mapM (tryTcDiscardingErrs (return Nothing) . fmap Just . tcLookupClass) names
    usual tc = isAlgTyCon tc && not (isClassTyCon tc) && not (isTypeDataTyCon tc)
    header e (Case cls dit) = liftIO $ do
      line (out e)
      class_ e cls
      each e (ty e) (dit_cls_tys dit)
      tycon e (dit_tc dit) >> each e (ty e) (dit_tc_args dit)
      tycon e (dit_rep_tc dit) >> each e (ty e) (dit_rep_tc_args dit)
      place (out e) (getSrcSpan (dit_rep_tc dit))
    denv cls = DerivEnv { denv_overlap_mode = Nothing, denv_tvs = [], denv_cls = cls, denv_inst_tys = [], denv_ctxt = InferContext Nothing
                        , denv_skol_info = unkSkol, denv_strat = Nothing }
    caseOf rep cls = do
      envs <- tcGetFamInstEnvs
      let (tc, args) = case tyConFamInst_maybe rep of
            Just (fam, pats) -> (fam, pats)
            Nothing -> (rep, mkTyVarTys (tyConTyVars rep))
          wanted = tyVarKind (last (classTyVars cls))
          generic1 = className cls == gen1ClassName
          kept = if generic1 || not (isLiftedTypeKind wanted) then drop_ args else Just args
          drop_ as = if null as || isNothing (getTyVar_maybe (last as)) then Nothing else Just (init as)
      return $ do
        as <- kept
        let kind = typeKind (mkTyConApp tc as)
            clsTys = [ k | generic1, Just (_, _, k, _) <- [splitFunTy_maybe kind] ]
            (rep', repArgs, _) = tcLookupDataFamInst envs tc as
        guard (generic1 && not (null clsTys) || kind `tcEqKind` wanted)
        guard (not (null (classTyVars cls)))
        return (Case cls (DerivInstTys clsTys tc as rep' repArgs (buildDataConInstArgEnv rep' repArgs)))

-- | With every extension on that deriving asks for.
extended :: TcM a -> TcM a
extended = foldr (\x f -> setXOptM x . f) id
  [ X.DeriveDataTypeable, X.DeriveFunctor, X.DeriveFoldable, X.DeriveTraversable, X.DeriveGeneric, X.DeriveLift, X.EmptyDataDeriving ]
