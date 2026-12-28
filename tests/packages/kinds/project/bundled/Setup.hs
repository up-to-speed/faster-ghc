module Main (main) where

import Distribution.Simple
import Distribution.Simple.LocalBuildInfo
import System.FilePath ((</>))
import System.Process (callProcess)

main :: IO ()
main = defaultMainWithHooks simpleUserHooks
    { buildHook = \package info hooks flags -> do
        withLibLBI package info $ \_ component -> do
            let folder = componentBuildDir info component
            callProcess "cc" ["-c", "cbits/bundled.c", "-o", folder </> "bundled.o"]
            callProcess "ar" ["-rcs", folder </> "libCbundled.a", folder </> "bundled.o"]
            callProcess "cc" ["-shared", folder </> "bundled.o", "-o", folder </> "libbundled.dylib", "-install_name", "@rpath/libbundled.dylib"]
        buildHook simpleUserHooks package info hooks flags
    }
