{-# LANGUAGE OverloadedStrings #-}
-- | Stage `deriving`: what `tcDeriving` makes of the deriving clauses and `deriving` declarations of a group.
--
-- For this, the group's types, classes and instances are type checked a first time as soon as it is renamed. `out/hi-tool deriving` gives our `tc_deriving`
-- the same.
module Deriving (writeDeriving) where

import Control.Concurrent.MVar (modifyMVar_, readMVar)
import Control.Monad
import qualified Data.IntMap.Strict as IM
import Data.Maybe (fromMaybe)

import GHC.Core.TyCo.Rep ()
import GHC.Data.Bag
import GHC.Data.FastString
import GHC.Driver.Env (HscEnv (..))
import GHC.Driver.Session
import GHC.Hs
import GHC.Tc.Deriv (DerivInfo (..), tcDeriving)
import GHC.Tc.TyCl (tcTyAndClassDecls)
import GHC.Tc.Types hiding (Env)
import GHC.Tc.Utils.Env (InstBindings (..), InstInfo (..), tcAddDataFamConPlaceholders, tcAddPatSynPlaceholders)
import GHC.Tc.Utils.Monad hiding (Env)
import GHC.Types.Fixity.Env (FixItem (..))
import GHC.Types.Name
import GHC.Types.Name.Cache (NameCache (..))
import GHC.Types.Name.Set (allUses, emptyDUs)
import GHC.Types.TyThing (TyThing (..))
import GHC.Types.Unique (getKey, getUnique)
import GHC.Types.Unique.FM (nonDetUFMToList)
import GHC.Types.Unique.Set (nonDetEltsUniqSet)
import GHC.Unit.Module.Env (extendModuleEnv, lookupModuleEnv, moduleEnvElts)

import Core
import Group
import Out
import Syntax

-- | Writes the file for a group of declarations that has something to derive.
writeDeriving :: FilePath -> TcGblEnv -> HsGroup GhcRn -> TcM ()
writeDeriving path outer group = trial outer $ \errors -> do
  let types = hs_tyclds group
      patterns = case hs_valds group of
        XValBindsLR (NValBinds binds _) -> getPatSynBinds binds
        _ -> []
  tcAddDataFamConPlaceholders (types >>= group_instds) $ tcAddPatSynPlaceholders patterns $ do
    (gbl, _, infos, _) <- tcTyAndClassDecls types
    let clauses = [ i | i <- infos, not (null (di_clauses i)) ]
    failIfErrsM
    unless (null clauses && null (hs_derivds group)) $ setGblEnv gbl { tcg_dus = emptyDUs } $ do
      flags <- getDynFlags
      loc <- getSrcSpanM
      env' <- getTopEnv
      taken <- readTcRef (tcg_dfun_n gbl)
      tree <- liftIO newTree
      let e = (env tree) { live = True, home = Just (tcg_mod gbl), reach = -1 }
          t = tree { env = e }
      liftIO $ do
        environment e flags gbl
        w e "\nplace" >> place (out e) loc
        w e "\nfixities" >> each e (\(u, FixItem o f) -> unique (out e) u >> str e (occNameMangledFS o) >> tree_ t f) (nonDetUFMToList (tcg_fix_env gbl))
        w e "\ntaken" >> occs e taken
        w e "\ninline" >> n_ e (if gopt Opt_InlineGenericsAggressively flags then 2 else if gopt Opt_InlineGenerics flags then 1 else 0)
        w e "\ntycons" >> each e (near e . ATyCon) (tcg_tcs gbl)
        w e "\ninfos" >> each e (info t) clauses
        w e "\ndecls" >> tree_ t (hs_derivds group)
        wiredIn e
        settle e
      -- A first time without looking: then GHC has read what it needs of interface files, and all numbers that it takes are for deriving.
      let cache = nsNames (hsc_NC env')
          me = tcg_mod gbl
      names <- liftIO $ readMVar cache
      trial gbl $ \_ -> void $ tcDeriving infos (hs_derivds group)
      liftIO $ modifyMVar_ cache $ \new -> return $ extendModuleEnv new me $ fromMaybe emptyOccEnv $ lookupModuleEnv names me
      before <- liftIO uniqueCounter
      others <- liftIO $ known env'
      result <- tryM $ tcDeriving infos (hs_derivds group)
      after <- liftIO uniqueCounter
      others' <- liftIO $ known env'
      bad <- failed errors
      safe <- readTcRef (tcg_safe_infer gbl)
      liftIO $ case result of
        Right (gbl', insts, binds) | not bad -> do
          w e "\nderived" >> b_ e True >> word (out e) before >> word (out e) (after - before - fromIntegral (others' - others))
          w e "\nnew" >> each e (derived t) (bagToList insts)
          w e "\nbinds" >> tree_ t binds
          -- Both lists have the newest first.
          w e "\nfams" >> each e (famInstance e) (reverse (take (length (tcg_fam_insts gbl') - length (tcg_fam_insts gbl)) (tcg_fam_insts gbl')))
          w e "\nenv" >> each e (nameOf e . getName) (reverse (take (length (tcg_insts gbl') - length (tcg_insts gbl)) (tcg_insts gbl')))
          w e "\nuses" >> each e (nameOf e) (nonDetEltsUniqSet (allUses (tcg_dus gbl')))
          w e "\nsafe" >> b_ e safe
        _ -> w e "\nderived" >> b_ e False
      liftIO $ save t path "deriving"

-- | A data type's deriving clauses.
info :: Tree -> DerivInfo -> IO ()
info t i = do
  let e = env t
  line (out e)
  tycon e (di_rep_tc i)
  each e (\(n, v) -> nameOf e n >> var e v) (di_scoped_tvs i)
  tree_ t (di_clauses i)

derived :: Tree -> InstInfo GhcRn -> IO ()
derived t (InstInfo i b) = do
  let e = env t
  instance_ e i
  each e (nameOf e) (ib_tyvars b)
  tree_ t (ib_binds b)
  tree_ t (ib_pragmas b)
  each e (n_ e . fromEnum) (ib_extensions b)
  b_ e (ib_derived b)

-- | How many names the name cache has. Each took a unique number when it came.
known :: HscEnv -> IO Int
known e = sum . map (length . nonDetOccEnvElts) . moduleEnvElts <$> readMVar (nsNames (hsc_NC e))

-- | The names in a set, which only keeps the strings' numbers.
occs :: Env -> OccSet -> IO ()
occs e set = do
  table <- getFastStringTable
  let texts = IM.fromList [ (fromIntegral (getKey (getUnique s)), s) | a <- table, b <- a, s <- b ]
  each e (\(s, text) -> n_ e (if s == varName then 0 else if s == dataName then 1 else if s == tcClsName then 2 else 3) >> str e text)
    [ (s, text) | (u, spaces) <- nonDetUFMToList set, Just text <- [IM.lookup (fromIntegral (getKey u)) texts], s <- nonDetEltsUniqSet spaces ]
