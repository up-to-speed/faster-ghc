module Main (main) where

import Distribution.PackageDescription (PackageDescription (package), libName)
import Distribution.Pretty (prettyShow)
import Distribution.Simple
import Distribution.Simple.BuildPaths (autogenComponentModulesDir)
import Distribution.Simple.LocalBuildInfo
import System.Directory (createDirectoryIfMissing)
import System.FilePath ((</>))

main :: IO ()
main = defaultMainWithHooks simpleUserHooks
    { buildHook = \package_ info hooks flags -> do
        withLibLBI package_ info $ \_ component -> do
            let folder = autogenComponentModulesDir info component </> "Custom"
            createDirectoryIfMissing True folder
            writeFile (folder </> "Written.hs") (unlines
                [ "module Custom.Written where", "written :: String", "written = " ++ show ("Setup.hs of " ++ prettyShow (package package_)) ])
        buildHook simpleUserHooks package_ info hooks flags
    }
