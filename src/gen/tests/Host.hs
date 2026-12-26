{-# LANGUAGE MagicHash, UnboxedTuples #-}
-- | Loads code made by fhc into this process, which GHC built, and runs it several times.
-- Template Haskell does the same.
--
-- usage: Host object|dylib FILE CLOSURE COUNT
module Main (main) where

import Control.Monad (forM_, when)
import qualified Data.Map as Map
import Foreign (Ptr, nullPtr)
import Foreign.C (CInt (..), CString, peekCString, withCString)
import GHC.Exts (Ptr (..), addrToAny#)
import System.Environment (getArgs)
import System.IO (hFlush, stdout)
import System.Mem (performMajorGC)

foreign import ccall "initLinker_" initLinker :: CInt -> IO ()
foreign import ccall "loadObj" loadObj :: CString -> IO CInt
foreign import ccall "resolveObjs" resolveObjs :: IO CInt
foreign import ccall "lookupSymbol" lookupSymbol :: CString -> IO (Ptr ())
foreign import ccall "setKeepCAFs" setKeepCAFs :: IO ()
foreign import ccall "dlopen" dlopen :: CString -> CInt -> IO (Ptr ())
foreign import ccall "dlsym" dlsym :: Ptr () -> CString -> IO (Ptr ())
foreign import ccall "dlerror" dlerror :: IO CString

main :: IO ()
main = do
  [how, path, name, count] <- getArgs
  -- fhc writes no tables that say which top-level values a function needs, so all of them have to
  -- stay, including those in libraries. GHC does this for itself too (`keepCAFsForGHCi`).
  setKeepCAFs
  closure <- case how of
    "object" -> do
      initLinker 1 -- the same for the code it loads
      loaded <- withCString path loadObj
      resolved <- resolveObjs
      when (loaded == 0 || resolved == 0) $ fail "can't load the object"
      withCString ('_' : name) lookupSymbol
    _ -> do
      library <- withCString path (`dlopen` 10) -- RTLD_NOW | RTLD_GLOBAL
      when (library == nullPtr) $ dlerror >>= peekCString >>= fail
      withCString name (dlsym library)
  when (closure == nullPtr) $ fail ("no " ++ name)
  let Ptr address = closure
      action = case addrToAny# address of (# x #) -> x :: IO ()
  forM_ [1 .. read count :: Int] $ \_ -> do
    () <- action
    performMajorGC
  -- This also makes sure that the process has the containers library, for the programs that use it.
  putStrLn (Map.findWithDefault "?" count (Map.singleton count "done"))
  hFlush stdout
