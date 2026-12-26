{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE OverloadedStrings #-}
-- | All that goes into a module's interface file, as GHC has it before it makes the file: the tidied declarations, what the renamer found out
-- about imports and exports, and the flags that count. `fhc.exact.core.NewIface` reads it, and must make the same file of it.
module NewIface (Module' (..), writeInputs) where

import qualified Data.Set as Set
import System.FilePath (normalise)

import GHC.Core.ConLike (conLikeName)
import GHC.Core.InstEnv
import GHC.Core.TyCon (tyConName)
import qualified GHC.Data.EnumSet as EnumSet
import GHC.Data.FastString (fsLit, mkFastStringByteString)
import GHC.Driver.Env
import GHC.Driver.Plugins (LoadedPlugin (..), Plugins (..))
import GHC.Driver.Session
import GHC.Fingerprint (Fingerprint (..))
import GHC.Hs.Doc (WithHsDocIdentifiers (..))
import GHC.Hs.Extension (GhcRn)
import GHC.HsToCore.Usage (mkUsedNames)
import GHC.Tc.Types (TcGblEnv (..))
import GHC.Types.Annotations
import GHC.Types.CompleteMatch (CompleteMatch (..))
import GHC.Types.Fixity.Env (FixItem (..))
import GHC.Types.Name
import GHC.Types.Name.Env
import GHC.Types.Name.Set (nameSetElemsStable)
import GHC.Types.SafeHaskell
import GHC.Types.SourceFile
import GHC.Types.SourceText
import GHC.Types.SrcLoc (unLoc)
import GHC.Types.TyThing (isImplicitTyThing)
import GHC.Types.TypeEnv (typeEnvElts)
import GHC.Types.Unique.DSet (uniqDSetToList)
import GHC.Unit.External (eps_PIT)
import GHC.Unit.Module
import GHC.Unit.Module.Deps
import GHC.Unit.Module.Imported
import GHC.Unit.Module.ModDetails
import GHC.Unit.Module.ModIface (mi_hsc_src, mi_module)
import GHC.Unit.Module.ModSummary
import GHC.Unit.Module.Warnings
import GHC.Utils.Binary
import GHC.Utils.Outputable (ppr, showSDocUnsafe)

import Core
import Out

-- | What the type checker's result doesn't have, or not in the end.
data Module' = Module'
  { usedTh :: Bool, usages :: [Usage], fixities :: NameEnv FixItem, hpcUsed :: Bool, warnings :: Warnings GhcRn
  , safeSoFar :: Bool  -- ^ `tcg_safe_infer` before GHC looked at the imports.
  }

writeInputs :: FilePath -> HscEnv -> ModSummary -> TcGblEnv -> Module' -> ModDetails -> IO ()
writeInputs path env summary g x d = do
  o <- newOut
  e <- newEnv o
  let m = tcg_mod g
      here n = nameIsLocalOrFrom m n
      -- As in `mkIface_`
      things = [t | t <- typeEnvElts (md_types d), not (isImplicitTyThing t), not (isWiredInName (getName t)), here (getName t)]
      insts = instEnvElts (md_insts d)
  wiredIn e
  mapM_ (near e) things
  w e "module" >> module_ o m
  w e "\noptimised" >> b_ e (not (gopt Opt_OmitInterfacePragmas dflags))
  w e "\nsource" >> n_ e (case ms_hsc_src summary of HsSrcFile -> 0; HsBootFile -> 1; HsigFile -> 2)
  fingerprint e (ms_hs_hash summary)
  w e "\nthings" >> each e (thing e) things
  w e "\ninsts" >> each e (instance_ e) insts
  w e "\nfaminsts" >> each e (famInstance e) (md_fam_insts d)
  w e "\nrules" >> n_ e (length (md_rules d))
  w e "\nexports" >> each e (avail e) (md_exports d)
  w e "\nfixities" >> each e (\(FixItem occ f) -> occName_ e occ >> fixity e f) (nonDetNameEnvElts (fixities x))
  w e "\nwarnings" >> case warnings x of
    WarnAll t -> n_ e 1 >> warning e t
    WarnSome ds es -> n_ e 0 >> each e (\(occ, t) -> occName_ e occ >> warning e t) ds >> each e (\(n, t) -> nameOf e n >> warning e t) es
  w e "\ncomplete" >> each e (\c -> each e (nameOf e . conLikeName) (uniqDSetToList (cmConLikes c)) >> maybe (n_ e 0) (nameOf e . tyConName) (cmResultTyCon c))
    (md_complete_matches d)
  w e "\nannotations" >> each e (annotation e) (md_anns d)
  w e "\nsafe" >> n_ e (safeCode (safeHaskell dflags)) >> mapM_ (b_ e) [safeInfer dflags, safeInferred dflags, safeSoFar x, not (null (tcg_rules g))]
  w e "\nused" >> b_ e (usedTh x) >> b_ e (hpcUsed x)
  imports e (tcg_imports g)
  -- Those modules of which GHC has only the interface of an `hs-boot` file. In a cycle it may have compiled the module itself already.
  pit <- eps_PIT <$> hscEPS env
  w e "\nboots" >> each e (module_ o)
    [ b | (i, _) <- installedModuleEnvElts (imp_boot_mods (tcg_imports g)), let b = Module (RealUnit (Definite (moduleUnit i))) (moduleName i)
    , maybe True ((== HsBootFile) . mi_hsc_src) (lookupIfaceByModule (hsc_HUG env) pit b) ]
  w e "\nplugins" >> each e (module_ o) [mi_module (lpModule p) | p <- loadedPlugins (hsc_plugins env)]
  w e "\nnames" >> each e (nameOf e) (nameSetElemsStable (mkUsedNames g))
  w e "\nhome" >> str e (unitIdFS (homeUnitId_ dflags)) >> b_ e (safeImplicitImpsReq dflags)
  -- Files that count, except interfaces of used modules
  w e "\nfiles" >> each e (usage e) [u | u <- usages x, isFile u]
  flags e m
  fronts e >>= finish o path "iface"
  where
    dflags = hsc_dflags env
    isFile = \case UsagePackageModule {} -> False; UsageHomeModule {} -> False; _ -> True
    -- What `fingerprintDynFlags`, `fingerprintOptFlags` and `fingerprintHpcFlags` look at
    flags e m = do
      w e "\nflags"
      if mainModIs (hsc_HUE env) == m then n_ e 1 >> maybeString e (mainFunIs dflags) else n_ e 0
      n_ e (safeCode (safeHaskell dflags))
      n_ e (maybe 0 ((+ 1) . fromEnum) (language dflags))
      each e (n_ e . fromEnum) (EnumSet.toList (extensionFlags dflags))
      each e (string e . normalise) (flattenIncludes (includePaths dflags) { includePathsQuoteImplicit = [] })
      b_ e (gopt Opt_PIC dflags)
      let (cpp, fp) = opt_P_signature dflags
      each e (string e) cpp >> fingerprint e fp
      string e (hcSuf dflags)
      n_ e (if sccProfilingEnabled dflags then fromEnum (profAuto dflags) else 0)
      mapM_ (b_ e . (`gopt` dflags)) [Opt_Ticky, Opt_Ticky_Allocd, Opt_Ticky_LNE, Opt_Ticky_Dyn_Thunk, Opt_Ticky_Tag]
      each e (b_ e . (`gopt` dflags)) (EnumSet.toList codeGenFlags)
      n_ e (debugLevel dflags) >> n_ e (length (callerCcFilters dflags)) >> b_ e (gopt Opt_WriteIfSimplifiedCore dflags)
      each e (n_ e . fromEnum) (filter (`EnumSet.member` optimisationFlags) (EnumSet.toList (generalFlags dflags)))
      if gopt Opt_Hpc dflags then n_ e 1 >> string e (hpcDir dflags) else n_ e 0

imports :: Env -> ImportAvails -> IO ()
imports e i = do
  w e "\nimports" >> each e (\(m, bys) -> module_ (out e) m >> n_ e (how bys)) (moduleEnvToList (imp_mods i))
  w e "\ndeps"
  each e gwib (installedModuleEnvElts (imp_direct_dep_mods i))
  each e unit (Set.toList (imp_dep_direct_pkgs i))
  b_ e (imp_trust_own_pkg i)
  each e unit (Set.toList (imp_trust_pkgs i))
  each e gwib (installedModuleEnvElts (imp_boot_mods i))
  each e (str e . moduleNameFS) (imp_sig_mods i)
  each e (module_ (out e)) (imp_orphs i)
  each e (module_ (out e)) (imp_finsts i)
  where
    unit = str e . unitIdFS
    gwib (m, GWIB n b) = unit (moduleUnit m) >> str e (moduleNameFS n) >> b_ e (b == IsBoot)
    -- 1 if an import of the module is marked `safe`
    how bys = if or [imv_is_safe v | ImportedByUser v <- bys] then 1 else 0

usage :: Env -> Usage -> IO ()
usage e = \case
  UsageFile f h l -> w e "File" >> str e f >> fingerprint e h >> maybeString e l
  UsageMergedRequirement m h -> w e "Merged" >> module_ (out e) m >> fingerprint e h
  UsageHomeModuleInterface m u h -> w e "Interface" >> str e (moduleNameFS m) >> str e (unitIdFS u) >> fingerprint e h
  _ -> error "usage"

warning :: Env -> WarningTxt GhcRn -> IO ()
warning e = \case
  WarningTxt c s ts -> b_ e False >> maybe (n_ e 0) (str e . fsLit . showSDocUnsafe . ppr . unLoc . iwc_wc . unLoc) c >> source (unLoc s) >> each e text_ ts
  DeprecatedTxt s ts -> b_ e True >> n_ e 0 >> source (unLoc s) >> each e text_ ts
  where
    source = \case SourceText t -> n_ e 1 >> str e t; NoSourceText -> n_ e 0
    text_ l = case unLoc l of
      WithHsDocIdentifiers (StringLiteral s t _) ns -> source s >> str e t >> each e (nameOf e . unLoc) ns

-- | The target and the bytes that stand for the payload in a file.
annotation :: Env -> Annotation -> IO ()
annotation e a = do
  case ann_target a of
    NamedTarget n -> w e "Name" >> occName_ e (nameOccName n)
    ModuleTarget m -> w e "Module" >> module_ (out e) m
  bh <- openBinMem 1024
  put_ bh (ann_value a)
  withBinBuffer bh (str e . mkFastStringByteString)

occName_ :: Env -> OccName -> IO ()
occName_ e o = w e (space o) >> str e (occNameMangledFS o)

fingerprint :: Env -> Fingerprint -> IO ()
fingerprint e (Fingerprint a b) = word (out e) a >> word (out e) b

string :: Env -> String -> IO ()
string e = str e . fsLit

maybeString :: Env -> Maybe String -> IO ()
maybeString e = maybe (n_ e 0) (\s -> n_ e 1 >> string e s)

-- | As interface files have it (`trustInfoToNum`)
safeCode :: SafeHaskellMode -> Int
safeCode = \case Sf_None -> 0; Sf_Unsafe -> 1; Sf_Trustworthy -> 2; Sf_Safe -> 3; Sf_SafeInferred -> 4; Sf_Ignore -> 0
