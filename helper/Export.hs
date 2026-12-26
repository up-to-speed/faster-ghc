{-# LANGUAGE LambdaCase #-}
-- | Exports GHC's interface files as one fhc dependency database, in the format of
-- docs/interfaces.md.
--
-- Every interface of the packages asked for, and of everything they depend on, is read and
-- typechecked by GHC itself. A walk from each module's exports and instances then writes every
-- entity it reaches.
module Main (main) where

import Control.Concurrent
import Control.Monad
import Control.Monad.IO.Class
import Data.Bits
import qualified Data.ByteString.Char8 as BC
import Data.IORef
import Data.List (partition, sortOn)
import qualified Data.Map.Strict as M
import Data.Maybe
import qualified Data.Set as Set
import Data.Version (showVersion)
import Data.Word
import GHC.Conc (getNumProcessors)
import System.Directory (renameFile)
import System.Environment
import System.Exit
import System.IO
import System.IO.Unsafe (unsafePerformIO)

import GHC hiding (SuccessFlag (..), load)
import GHC.Builtin.Names (gHC_PRIM)
import GHC.Builtin.Utils (ghcPrimExports)
import GHC.Core.FamInstEnv
import GHC.Core.InstEnv
import GHC.Data.FastString
import GHC.Data.Maybe (MaybeErr (..))
import GHC.Driver.Env (hsc_units)
import GHC.Driver.Env.Types (HscEnv (..))
import GHC.Driver.Session
import GHC.Iface.Load (importDecl, loadInterface)
import GHC.Tc.Utils.Monad (initIfaceCheck)
import GHC.Types.Avail
import GHC.Types.Id (isImplicitId)
import GHC.Types.Name
import GHC.Types.TyThing (TyThing (..))
import GHC.Types.TypeEnv
import GHC.Types.Unique.Set (elementOfUniqSet, mkUniqSet)
import GHC.Unit
import GHC.Unit.Env (ue_eps)
import GHC.Unit.External (eucEPS, eps_fam_inst_env)
import GHC.Unit.Module.Deps
import GHC.Unit.Module.ModDetails
import GHC.Unit.Module.ModIface
import GHC.Utils.Encoding (zEncodeString)
import GHC.Utils.Outputable (text)

import Canon
import Compat (Piece (..), WhereFrom (..), mangledText, moduleWarning, pieces)
import Earlier
import Entities
import Load
import Tables

-- ---------------------------------------------------------------------------------------------
-- Command line

data Options = Options
  { oLibdir :: FilePath
  , oOut :: FilePath
  , oDbs :: [FilePath]
  , oUnits :: [String]
  , oOnto :: Maybe FilePath
    -- ^ A finished database to start from. Its packages stay in it, whether they are wanted or not.
  , oText :: Maybe FilePath
  , oStats :: Bool
  }

usage :: String
usage = "usage: export --libdir DIR --out FILE [--onto DATABASE] [--package-db DIR].. [--unit ID].. [--text FILE] [--stats] [@FILE]"

options :: [String] -> IO Options
options = go (Options "" "" [] [] Nothing Nothing False)
  where
    go o = \case
      [] | null (oLibdir o) || null (oOut o) -> hPutStrLn stderr usage >> exitWith (ExitFailure 2)
         | otherwise -> pure o { oDbs = reverse (oDbs o), oUnits = reverse (oUnits o) }
      "--libdir" : x : r -> go o { oLibdir = x } r
      "--out" : x : r -> go o { oOut = x } r
      "--package-db" : x : r -> go o { oDbs = x : oDbs o } r
      "--unit" : x : r -> go o { oUnits = x : oUnits o } r
      "--onto" : x : r -> go o { oOnto = Just x } r
      "--text" : x : r -> go o { oText = Just x } r
      "--stats" : r -> go o { oStats = True } r
      ('@' : f) : r -> readFile f >>= \s -> go o (lines s ++ r)
      x : _ -> hPutStrLn stderr ("export: unknown argument " ++ x ++ "\n" ++ usage) >> exitWith (ExitFailure 2)

main :: IO ()
main = do
  o <- getArgs >>= options
  threads <- getNumProcessors
  setNumCapabilities (min 8 threads)
  runGhc (Just (oLibdir o)) $ do
    logger <- getLogger
    flags0 <- getSessionDynFlags
    -- `-dynamic` makes GHC look for the interfaces of dynamic libraries, when it looks for some itself.
    let args = ["-dynamic", "-hide-all-packages", "-no-user-package-db", "-package-env", "-"]
            ++ concat [["-package-db", d] | d <- oDbs o]
    (flags1, _, _) <- parseDynamicFlags logger flags0 (map noLoc args)
    _ <- setSessionDynFlags (flags1 `gopt_unset` Opt_IgnoreInterfacePragmas) { ghcLink = NoLink }
    env <- getSession
    liftIO (export o env)

-- ---------------------------------------------------------------------------------------------
-- Modules and units

putExports :: E -> [AvailInfo] -> IO (Word32, Word32)
putExports e as = do
  first <- (`quot` exportW) <$> bufLen (eExports e)
  forM_ (map pieces as) $ \case
    (Nothing, ps) -> mapM_ (put 0) ps
    (Just p, ps) -> do
      p' <- nameRef e p
      -- The type first, then what belongs to it.
      let (own, others) = partition ((== p) . pName) ps
      mapM_ (put 0) own
      mapM_ (put p') others
  end <- (`quot` exportW) <$> bufLen (eExports e)
  pure (if first == end then 0 else fromIntegral first, fromIntegral (end - first))
  where
    put parent (Piece n source ns) = do
      r <- nameRef e n
      when (r /= 0) $ do
        s <- str e source
        void $ record (eExports e) exportW [s, r, parent, ns]

putModule :: E -> [Module] -> Word32 -> Loaded -> IO [Word32]
putModule e exposed unitIx l = do
  let m = lModule l
      iface = lIface l
  (first, n) <- putExports e (if m == gHC_PRIM then ghcPrimExports else md_exports (lDetails l))
  name <- str e (moduleNameFS (moduleName m))
  prefix <- string e (zEncodeString (unitString (moduleUnit m)) ++ "_" ++ zEncodeString (moduleNameString (moduleName m)) ++ "_")
  let orphans = [i | o <- dep_orphs (mi_deps iface), Just i <- [lookupModuleEnv (eModIx e) o]]
      flags = (if m `elem` exposed then 1 else 0) .|. (if mi_orphan (mi_final_exts iface) then 2 else 0)
  os <- list e orphans
  warning <- maybe (pure 0) (string e) (moduleWarning iface)
  pure [name, unitIx, prefix, flags, first, n, os, count orphans, warning, 0, 0, 0]

export :: Options -> HscEnv -> IO ()
export o env = do
  let st = hsc_units env
  wanted <- either (\m -> hPutStrLn stderr m >> exitWith (ExitFailure 1)) pure (closure st (oUnits o))
  earlier <- mapM readEarlier (oOnto o)
  there <- maybe (pure []) (fmap (map fst) . earlierUnits) earlier
  older <- maybe (pure []) earlierModules earlier
  let known = mkUniqSet there
      units = filter (\u -> not (unitIdFS (realId st u) `elementOfUniqSet` known)) wanted
      firstUnit = fromIntegral (length there) + 1
      firstModule = fromIntegral (length older) + 1
  loaded <- load env units
  let mods = map lModule loaded
      modIx = mkModuleEnv (zip (older ++ mods) [1 ..])
      fams = extendFamInstEnvList emptyFamInstEnv (concatMap (md_fam_insts . lDetails) loaded)
      byModule = mkModuleEnv [(lModule l, l) | l <- loaded]
  e <- newE earlier (ask env) (face env) modIx (olderFamilies env older earlier, fams) loaded

  when (isNothing earlier) (primitives e)
  records <- forM (zip [firstUnit ..] units) $ \(u, info) -> do
    let exposed = [mkModule (unitOf info) m | (m, Nothing) <- unitExposedModules info]
    mapM (putModule e exposed u) (mapMaybe (lookupModuleEnv byModule) (ownModules info))
  forM_ (concat records) (record (eModules e) moduleW)
  forM_ units $ \info -> do
    let PackageName pkg = unitPackageName info
    ms <- fmap concat $ forM (unitExposedModules info) $ \(name, from) -> do
      s <- str e (moduleNameFS name)
      case lookupModuleEnv modIx (fromMaybe (mkModule (unitOf info) name) from) of
        Just i -> pure [s, i]
        Nothing -> pure []
    l <- list e ms
    ident <- string e (unitIdString (realId st info))
    name <- str e pkg
    version <- string e (showVersion (unitPackageVersion info))
    wired <- string e (unitIdString (unitId info))
    void $ record (eUnits e) unitW [ident, name, version, l, count ms `quot` 2, wired]

  forM_ (zip [firstModule ..] loaded) $ \(m, l) -> do
    let d = lDetails l
    forM_ (sortOn (occNameFSString . getOccName . instanceDFunId) (instEnvElts (md_insts d))) (putInst e m)
    forM_ (md_fam_insts d) (putFamInst e m)
    forM_ (md_complete_matches d) (putComplete e)
    when (quotes (lIface l)) $ forM_ (typeEnvElts (md_types d)) $ \t -> do
      -- What belongs to a type or class comes with it.
      let own = case t of
            -- `$fld:..` is a function lifted out of a record's field.
            AnId i -> not (isImplicitId i) && mangledText (getOccName i) == occNameFS (getOccName i)
            ACoAxiom _ -> False
            _ -> True
      when (own && take 1 (occNameFSString (getOccName t)) /= "$") (void (nameRef e (getName t)))
  drain e
  writeDatabase (oOut o) e
  forM_ (oText o) $ \f -> withFile f WriteMode $ \h -> do
    things <- readIORef (eThings e)
    canon h (eFamEnvs e) loaded things

  when (oStats o) $ do
    let say what b w = bufLen b >>= \n -> hPutStrLn stderr (what ++ ": " ++ show (n `quot` w))
    hPutStrLn stderr ("units: " ++ show (length units) ++ ", modules: " ++ show (length loaded))
    say "entities" (eEnts e) entW
    say "ids" (eIds e) idW
    say "type constructors" (eTycons e) tyconW
    say "data constructors" (eDatacons e) dataconW
    say "instances" (eInsts e) instW
    say "equations" (eFams e) famW
    say "type nodes" (typesBuf (eTypes e)) 4
    say "words" (wordsBuf (eWords e)) 1
    say "strings" (eStrOff e) 1
    readIORef (eOdd e) >>= mapM_ (\(k, n) -> hPutStrLn stderr ("left out: " ++ k ++ " (" ++ show n ++ ")")) . M.toList
  where
    occNameFSString = unpackFS . occNameFS
    -- What a module's quotes name, its splices put into other modules, even if it isn't exported.
    quotes iface = or [moduleUnit m == thUnit | UsagePackageModule {usg_mod = m} <- mi_usages iface]

-- | What GHC finds in the interfaces of packages that an earlier database has. It reads them when it's asked.
ask :: HscEnv -> Name -> IO (Maybe TyThing)
ask env n = found <$> initIfaceCheck (text "export") env (importDecl n)

face :: HscEnv -> Module -> IO (Maybe ModIface)
face env m = found <$> initIfaceCheck (text "export") env (loadInterface (text "export") m ImportBySystem)

found :: MaybeErr e a -> Maybe a
found = \case { Succeeded x -> Just x; Failed _ -> Nothing }

-- | The equations of open families in those packages. Hardly any function's representation depends on them, so they are read only then.
olderFamilies :: HscEnv -> [Module] -> Maybe Earlier -> FamInstEnv
olderFamilies env older = maybe emptyFamInstEnv $ \old -> unsafePerformIO $ do
  those <- Set.fromList <$> familyModules old
  forM_ [m | (i, m) <- zip [1 ..] older, i `Set.member` those] (face env)
  eps_fam_inst_env <$> eucEPS (ue_eps (hsc_unit_env env))

-- ---------------------------------------------------------------------------------------------
-- The file

writeDatabase :: FilePath -> E -> IO ()
writeDatabase out e = do
  let rest = [ (wordsBuf (eWords e), 1), (typesBuf (eTypes e), 4), (eUnits e, unitW), (eModules e, moduleW)
             , (eExports e, exportW), (eEnts e, entW), (eIds e, idW), (eTycons e, tyconW), (eDatacons e, dataconW)
             , (eClasses e, classW), (eInsts e, instW), (eFams e, famW), (ePats e, patW), (eCompletes e, completeW) ]
      off = eStrOff e
  offN <- bufLen off
  strN <- bytesLen (eStr e)
  ns <- forM rest $ \(b, w) -> bufLen b >>= \n -> pure (4 * n, n `quot` w)
  let sizes = (4 * offN, offN) : (strN, strN) : ns
      headerBytes = 192
      starts = scanl (\at (bytes, _) -> at + round8 bytes) headerBytes sizes
      header = [0x49434846, 1, 16] ++ concat [[fromIntegral s, fromIntegral n] | (s, (_, n)) <- zip starts sizes]
      tmp = out ++ ".tmp"
  h <- openBinaryFile tmp WriteMode
  hSetBuffering h (BlockBuffering (Just 1048576))
  hb <- newBuf
  bufPushAll hb header
  bufWrite h hb
  pad h (headerBytes - 4 * length header)
  bufWrite h off
  pad h (round8 (4 * offN) - 4 * offN)
  bytesWrite h (eStr e)
  pad h (round8 strN - strN)
  forM_ (zip rest ns) $ \((b, _), (bytes, _)) -> bufWrite h b >> pad h (round8 bytes - bytes)
  hClose h
  renameFile tmp out
  where
    round8 n = (n + 7) .&. complement 7
    pad h n = BC.hPut h (BC.replicate n '\0')
