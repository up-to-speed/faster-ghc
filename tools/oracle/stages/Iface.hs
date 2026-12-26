{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE OverloadedStrings #-}
-- | What GHC makes of interface files: for each module of a package its declarations and instances, as `importDecl` loads them.
-- `fhc.exact.core.IfaceDump` reads them.
module Iface (writeUnit) where

import Control.Monad
import Data.List (sortOn)
import qualified Data.Set as Set
import System.FilePath

import GHC.Core.FamInstEnv
import GHC.Core.InstEnv
import GHC.Core.Coercion.Axiom (coAxiomName)
import GHC.Data.FastString (fsLit)
import GHC.Data.Maybe
import GHC.Driver.Env
import GHC.Iface.Load
import GHC.Iface.Syntax
import GHC.Tc.Utils.Monad (initIfaceLoad)
import GHC.Types.Name
import GHC.Types.SafeHaskell
import GHC.Unit.External
import GHC.Unit.Info
import GHC.Unit.Module
import GHC.Unit.Module.Deps
import GHC.Unit.Module.ModIface
import GHC.Unit.State
import GHC.Utils.Outputable (ppr, showSDocUnsafe, text)

import Core
import Out

-- | One file per module of the unit. `unit@K/N` stands for the K-th of N parts, from 0: several processes can share a large one.
writeUnit :: HscEnv -> FilePath -> String -> IO ()
writeUnit env dir arg = do
  let (unit, share) = break (== '@') arg
      mine = case break (== '/') (drop 1 share) of
        (k, '/' : n) -> \i -> i `mod` read n == (read k :: Int)
        _ -> const True
      uid = stringToUnitId unit
      info = fromMaybe (error ("no unit " ++ unit)) (lookupUnitId (hsc_units env) uid)
      -- Modules that the package takes from another one aren't its own.
      own = [m | (m, Nothing) <- unitExposedModules info] ++ unitHiddenModules info
  forM_ [m | (i, m) <- zip [0 ..] own, mine i] $ \m -> writeModule env (dir </> unit ++ "-" ++ moduleNameString m <.> "things") (Module (RealUnit (Definite uid)) m)

writeModule :: HscEnv -> FilePath -> Module -> IO ()
writeModule env path m = do
  _ <- initIfaceLoad env (loadSysInterface (text "Iface") m)
  -- GHC keeps the interface without its declarations: read it again for their names.
  iface <- findAndReadIface env (text "Iface") (fmap toUnitId m) m NotBoot >>= \case
    Succeeded (i, _) -> pure i
    Failed _ -> error ("can't read " ++ path)
  let names = [ifName d | (_, d) <- mi_decls iface]
  things <- forM (filter (not . isWiredInName) names) $ \n -> initIfaceLoad env (importDecl n) >>= \case
    Succeeded t -> pure t
    Failed _ -> error ("can't load " ++ getOccString n)
  eps <- hscEPS env
  let here n = nameModule_maybe n == Just m
      insts = sortOn (getOccString . is_dfun_name) [i | i <- instEnvElts (eps_inst_env eps), here (is_dfun_name i)]
      famInsts = sortOn (getOccString . coAxiomName . fi_axiom) [i | i <- famInstEnvElts (eps_fam_inst_env eps), here (coAxiomName (fi_axiom i))]
  o <- newOut
  e <- (\x -> x { reach = 2 }) <$> newEnv o
  mapM_ (near e) things
  con o "module" >> module_ o m
  con o "\nthings" >> list o (thing e) things
  con o "\ninsts" >> list o (instance_ e) insts
  con o "\nfaminsts" >> list o (famInstance e) famInsts
  moduleInfo e iface
  wiredIn e
  fronts e >>= finish o path "things"

-- | What the interface says about the module as a whole.
moduleInfo :: Env -> ModIface -> IO ()
moduleInfo e i = do
  w e "\nexports" >> each e (avail e) (mi_exports i)
  w e "\nfixities" >> each e (\(o, f) -> occ o >> fixity e f) (mi_fixities i)
  w e "\ndeps"
  each e gwib (Set.toList (dep_direct_mods d))
  each e unit (Set.toList (dep_direct_pkgs d))
  each e unit (Set.toList (dep_plugin_pkgs d))
  each e unit (Set.toList (dep_trusted_pkgs d))
  each e gwib (Set.toList (dep_boot_mods d))
  each e (module_ (out e)) (dep_orphs d)
  each e (module_ (out e)) (dep_finsts d)
  w e "\nwarns" >> case mi_warns i of
    IfWarnAll t -> n_ e 1 >> warning t
    IfWarnSome ds es -> n_ e 0 >> each e (\(o, t) -> occ o >> warning t) ds >> each e (\(n, t) -> nameOf e n >> warning t) es
  w e "\ncomplete" >> each e (\(IfaceCompleteMatch cs r) -> each e (nameOf e) cs >> maybe (n_ e 0) (nameOf e . ifaceTyConName) r) (mi_complete_matches i)
  w e "\ntrust" >> n_ e (trust (getSafeMode (mi_trust i))) >> b_ e (mi_trust_pkg i)
  w e "\nflags" >> b_ e (mi_orphan (mi_final_exts i)) >> b_ e (mi_finsts (mi_final_exts i)) >> b_ e (mi_used_th i)
  where
    d = mi_deps i
    occ o = w e (space o) >> str e (occNameMangledFS o)
    gwib (u, GWIB m b) = unit u >> str e (moduleNameFS m) >> b_ e (b == IsBoot)
    unit = str e . unitIdFS
    trust = \case Sf_Unsafe -> 1; Sf_Trustworthy -> 2; Sf_Safe -> 3; Sf_SafeInferred -> 4; _ -> 0
    -- Whether it is a deprecation, and the category.
    warning = \case
      IfWarningTxt c _ _ -> b_ e False >> maybe (n_ e 0) (str e . fsLit . showSDocUnsafe . ppr) c
      IfDeprecatedTxt _ _ -> b_ e True >> n_ e 0
