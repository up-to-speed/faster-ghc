{-# LANGUAGE LambdaCase #-}
-- | Finds the packages asked for with everything they depend on, and typechecks all their
-- interfaces with one knot tied over every module, so nothing is loaded twice.
module Load (Loaded (..), closure, load, unitOf, realId, ownModules) where

import Control.Concurrent
import Control.Exception (finally)
import Control.Monad
import Data.IORef
import Data.Maybe
import System.Directory (doesFileExist)
import System.Exit
import System.FilePath
import System.IO

import GHC.Builtin.Names (gHC_PRIM)
import GHC.Data.FastString
import GHC.Data.Maybe (MaybeErr (..))
import qualified GHC.Data.ShortText as ST
import GHC.Driver.Env.KnotVars
import GHC.Driver.Env.Types
import GHC.Driver.Session
import GHC.Iface.Binary
import GHC.Iface.Load (findAndReadIface)
import GHC.IfaceToCore (typecheckIface)
import GHC.Tc.Utils.Monad (initIfaceCheck)
import GHC.Types.TypeEnv
import GHC.Types.Unique.Map
import GHC.Unit
import GHC.Unit.Module.ModDetails
import GHC.Unit.Module.ModIface
import GHC.Utils.Outputable (text)

import Compat (among)

data Loaded = Loaded { lModule :: !Module, lIface :: !ModIface, lDetails :: ModDetails }

-- | The units asked for, those every program needs, and everything they depend on.
closure :: UnitState -> [String] -> Either String [UnitInfo]
closure st roots = go [] emptyUniqMap (map wire (roots ++ ["ghc-prim", "ghc-bignum", "base", "template-haskell"]))
  where
    wire s = let u = UnitId (fsLit s) in fromMaybe u (among (wireMap st) u)
    go done _ [] = Right (reverse done)
    go done seen (u : us)
      | isJust (lookupUniqMap seen u) = go done seen us
      | otherwise = case lookupUnitId st u of
          Nothing -> Left ("export: no unit " ++ unitIdString u ++ " in the package databases")
          Just info -> go (info : done) (addToUniqMap seen u ()) (unitDepends info ++ us)

-- | The unit's id in its package database, when GHC calls it by another name (`base`).
realId :: UnitState -> UnitInfo -> UnitId
realId st u = fromMaybe (unitId u) (among (unwireMap st) (unitId u))

unitOf :: UnitInfo -> Unit
unitOf = RealUnit . Definite . unitId

ownModules :: UnitInfo -> [Module]
ownModules u = [mkModule (unitOf u) m | (m, Nothing) <- unitExposedModules u] ++ map (mkModule (unitOf u)) (unitHiddenModules u)

ifaceFile :: UnitInfo -> Module -> IO (Maybe FilePath)
ifaceFile u m = go [ST.unpack d </> moduleNameSlashes (moduleName m) <.> e | d <- unitImportDirs u, e <- ["dyn_hi", "hi"]]
  where
    go [] = pure Nothing
    go (f : fs) = doesFileExist f >>= \b -> if b then pure (Just f) else go fs

-- | Runs an action over a list on every core, keeping the order.
parallel :: (a -> IO b) -> [a] -> IO [b]
parallel f xs = do
  n <- getNumCapabilities
  slots <- forM xs $ \x -> (,) x <$> newEmptyMVar
  queue <- newMVar slots
  forM_ [1 .. n] $ \_ -> forkIO $ do
    let loop = modifyMVar queue (\case { [] -> pure ([], Nothing); (q : qs) -> pure (qs, Just q) }) >>= \case
          Nothing -> pure ()
          Just (x, out) -> do
            r <- newIORef Nothing
            (f x >>= writeIORef r . Just) `finally` (readIORef r >>= putMVar out)
            loop
    loop
  forM slots $ \(_, out) -> takeMVar out >>= maybe (hPutStrLn stderr "export: a worker failed" >> exitWith (ExitFailure 1)) pure

load :: HscEnv -> [UnitInfo] -> IO [Loaded]
load env units = do
  let profile = targetProfile (hsc_dflags env)
  ifaces <- fmap catMaybes $ flip parallel [(u, m) | u <- units, m <- ownModules u] $ \(u, m) ->
    if m == gHC_PRIM then prim m else ifaceFile u m >>= \case
      Nothing -> hPutStrLn stderr ("export: no interface file for " ++ moduleNameString (moduleName m)) >> pure Nothing
      Just f -> do
        i <- readBinIface profile (hsc_NC env) IgnoreHiWay QuietBinIFace f
        pure (Just (m, i))
  knots <- forM ifaces $ \(m, _) -> (,) m <$> newIORef emptyTypeEnv
  let knotEnv = mkModuleEnv knots
      env' = env { hsc_type_env_vars = KnotVars (map fst knots) (lookupModuleEnv knotEnv) }
  forM (zip ifaces knots) $ \((m, i), (_, knot)) -> do
    d <- initIfaceCheck (text "export") env' (typecheckIface i)
    writeIORef knot (md_types d)
    pure (Loaded m i d)
  where
    -- GHC.Prim has no file: GHC makes its interface up.
    prim m = findAndReadIface env (text "export") (toUnitId <$> m) m NotBoot >>= \case
      Succeeded (i, _) -> pure (Just (m, i))
      Failed _ -> pure Nothing

