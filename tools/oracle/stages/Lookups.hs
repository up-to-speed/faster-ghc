{-# LANGUAGE OverloadedStrings #-}
-- | What GHC finds among the instances that a module sees: which class instances match a constraint, and what type families reduce to.
-- `out/hi-tool lookups` asks our functions the same, with everything declared outside the program read from interface files.
module Lookups (writeLookups) where

import Control.Exception (evaluate)
import Control.Monad

import GHC.Core.FamInstEnv
import GHC.Core.InstEnv
import GHC.Core.Predicate (getClassPredTys_maybe)
import GHC.Core.Reduction (HetReduction (..), Reduction (..))
import GHC.Core.TyCo.Compare (eqType)
import GHC.Core.TyCo.Rep
import GHC.Core.TyCon
import GHC.Core.Class (Class, classTyCon, classTyVars)
import GHC.Core.TyCo.Rep (typeSize)
import GHC.Core.Type (expandTypeSynonyms, typeKind)
import GHC.Driver.Env (hscEPS)
import GHC.Driver.Env.Types (HscEnv)
import GHC.Types.Unique.DSet (mkUniqDSet, uniqDSetToList)
import GHC.Types.Var (varType)
import GHC.Unit.External (eps_fam_inst_env, eps_inst_env)
import GHC.Unit.Module.Deps (dep_orphs)
import GHC.Unit.Module.Env (mkModuleSet)
import GHC.Unit.Module.ModGuts

import Checks
import Core (Env (reach))

writeLookups :: HscEnv -> FilePath -> ModGuts -> IO ()
writeLookups env path g = do
  (allTypes, _) <- parts (mg_binds g)
  -- GHC loads what a type mentions when it first looks at it. The instances that come along must be there before we take the environment.
  forM_ (spread allTypes) $ \t -> evaluate (typeSize (expandTypeSynonyms t))
  eps <- hscEPS env
  let instances = InstEnvs (eps_inst_env eps) (mg_inst_env g) (mkModuleSet (mg_module g : dep_orphs (mg_deps g)))
      families = (eps_fam_inst_env eps, mg_fam_inst_env g)
      types = spread allTypes
      preds = [(c, ts) | t <- types, Just (c, ts) <- [getClassPredTys_maybe t]]
      classes = uniqDSetToList (mkUniqDSet (map fst preds))
  writeAnswers path "lookups" (\e -> e { reach = -1 }) $ \ask -> do
    forM_ types $ \t -> do
      ask "topNormaliseType_maybe" [T t] (maybe [] reduction (topNormaliseType_maybe families t))
      ask "normaliseType" [T t, N 0] (reduction (normaliseType families Nominal t))
      ask "normaliseType" [T t, N 1] (reduction (normaliseType families Representational t))
      case t of
        TyConApp tc as | isFamilyTyCon tc, length as >= tyConArity tc -> do
          ask "reduceTyFamApp_maybe" [T t, N 0] (maybe [] reduction (reduceTyFamApp_maybe families Nominal tc as))
          ask "reduceTyFamApp_maybe" [T t, N 1] (maybe [] reduction (reduceTyFamApp_maybe families Representational tc as))
          ask "topReduceTyFamApp_maybe" [T t] $ case topReduceTyFamApp_maybe families tc as of
            Nothing -> []
            Just (HetReduction r MRefl) -> reduction r
            Just (HetReduction r (MCo c)) -> reduction r ++ [C c]
        _ -> return ()
    forM_ preds $ uncurry (instances' ask instances)
    -- The program's own constraints mostly have one answer. Ask each class about other types too.
    unless (null classes) $ forM_ (zip3 [0 :: Int ..] types (cycle classes)) $ \(_, t, c) -> case classTyVars c of
      [v] | varType v `eqType` typeKind t -> instances' ask instances c [t]
      _ -> return ()
  where
    reduction (Reduction c t) = [C c, T t]

instances' :: Ask -> InstEnvs -> Class -> [Type] -> IO ()
instances' ask env c ts = forM_ [False, True] $ \safe -> do
  let (matches, unifiers, unsafe) = lookupInstEnv safe env c ts
      found (i, as) = V (instanceDFunId i) : [maybe (N 0) T a | a <- as]
  ask "lookupInstEnv" (N (fromEnum safe) : T (TyConApp (classTyCon c) ts) : []) $
    N (length matches) : concatMap found matches
      ++ [N (case unifiers of NoUnifiers canonical -> fromEnum (not canonical); OneOrMoreUnifiers _ -> 2), N (length unsafe)]
