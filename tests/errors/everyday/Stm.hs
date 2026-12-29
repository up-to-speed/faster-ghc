module Stm where

import Control.Concurrent
import Control.Concurrent.STM

transfer :: TVar Int -> TVar Int -> Int -> IO ()
transfer a b n = do
  x <- readTVar a
  writeTVar a (x - n)
  atomically (modifyTVar b (+ n))

printing :: TVar Int -> STM ()
printing v = do
  x <- readTVar v
  print x

blocked :: TVar Int -> IO ()
blocked v = atomically $ do
  x <- readTVarIO v
  check (x > 0)

spawn :: MVar Int -> IO ThreadId
spawn m = forkIO (takeMVar m)

fresh :: IO (TVar Int)
fresh = newTVar 0
