{-# LANGUAGE CApiFFI #-}
{-# LANGUAGE ScopedTypeVariables #-}
-- | Uses the parts of GHC's runtime system that need to know the program or the packages it is made of.
module Main (main) where

import Control.Concurrent
import Control.Exception
import Control.Monad
import qualified Data.Map.Strict as Map
import Data.Typeable (typeOf)
import Foreign hiding (void)
import Foreign.C
import System.Environment (getArgs, withArgs)
import System.Exit
import System.IO
import System.IO.Unsafe (unsafePerformIO)
import System.Mem (performGC)
import System.Mem.StableName (eqStableName, makeStableName)
import System.Timeout (timeout)

foreign import ccall "wrapper" mkCompare :: (Ptr CInt -> Ptr CInt -> IO CInt) -> IO (FunPtr (Ptr CInt -> Ptr CInt -> IO CInt))
foreign import ccall "stdlib.h qsort" qsort :: Ptr CInt -> CSize -> CSize -> FunPtr (Ptr CInt -> Ptr CInt -> IO CInt) -> IO ()
foreign import capi "math.h fabs" fabs :: Double -> Double
foreign import ccall "&free" freeAt :: FinalizerPtr CInt

counter :: MVar Int
counter = unsafePerformIO (newMVar 0)
{-# NOINLINE counter #-}

main :: IO ()
main = do
  hSetBuffering stdout LineBuffering
  -- C calls back into Haskell.
  compareInts <- mkCompare (\a b -> (\x y -> fromIntegral (fromEnum (compare x y) - 1)) <$> peek a <*> peek b)
  withArrayLen [3, 1, 2] $ \n p -> qsort p (fromIntegral n) 4 compareInts >> peekArray n p >>= print
  freeHaskellFunPtr compareInts
  print (fabs (-1.5))
  -- Threads, some of them bound to one of the system's.
  done <- newEmptyMVar
  forM_ [1 .. 10] $ \i -> (if even i then forkOS else forkIO) (modifyMVar_ counter (pure . (+ i)) >> putMVar done ())
  replicateM_ 10 (takeMVar done)
  readMVar counter >>= print
  print rtsSupportsBoundThreads
  -- Exceptions that the runtime system raises itself, and one that crosses threads.
  empty :: MVar () <- newEmptyMVar
  try (takeMVar empty) >>= \r -> putStrLn (either (\(e :: BlockedIndefinitelyOnMVar) -> show e) show r)
  try (evaluate (1 `div` (0 :: Int))) >>= \r -> putStrLn (either (\(e :: ArithException) -> show e) show r)
  try (evaluate (Map.fromList [(1 :: Int, 'a')] Map.! 2)) >>= \r -> putStrLn (either (\(e :: ErrorCall) -> show e) show r)
  timeout 20000 (threadDelay 5000000) >>= print
  t <- forkIO (threadDelay 5000000 `catch` \(e :: AsyncException) -> print e >> putMVar done ())
  yield >> threadDelay 1000 >> killThread t >> takeMVar done
  -- Memory: big numbers, garbage collection, finalizers in C and in Haskell.
  print (product [1 .. 60 :: Integer] `divMod` (10 ^ (40 :: Int) + 1))
  finalized <- newEmptyMVar
  do cell <- mallocForeignPtrBytes 64 :: IO (ForeignPtr CInt)
     p <- malloc
     foreignCell <- newForeignPtr freeAt p
     withForeignPtr foreignCell (`poke` 7) >> withForeignPtr cell (`poke` 8)
     key <- newMVar ()
     void (mkWeakMVar key (putMVar finalized "finalized"))
  performGC
  timeout 5000000 (takeMVar finalized) >>= print
  let big = Map.fromList [(i, show i) | i <- [1 .. 20000 :: Int]]
  print (sum (map length (Map.elems big)))
  (a, b) <- (,) <$> makeStableName big <*> makeStableName big
  print (eqStableName a b)
  s <- newStablePtr big
  deRefStablePtr s >>= print . Map.size
  freeStablePtr s
  print (typeOf big)
  withArgs ["one", "two"] getArgs >>= print
  hPutStrLn stderr "to stderr"
  exitWith (ExitFailure 7)
