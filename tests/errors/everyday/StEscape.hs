module StEscape where

import Control.Monad.ST
import Data.STRef

leaked :: Int
leaked = readRef (runST (newSTRef 0))
  where readRef r = runST (readSTRef r)

ref :: STRef s Int
ref = runST (newSTRef 0)

summed :: [Int] -> Int
summed xs = runST $ do
  r <- newSTRef 0
  mapM_ (\x -> modifySTRef r (+ x)) xs
  r

wrong :: ST s Int
wrong = do
  r <- newSTRef "a"
  readSTRef r
