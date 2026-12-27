{-# LANGUAGE RankNTypes #-}
module Polytypes where

import Control.Monad.ST (ST, runST)
import Data.STRef (modifySTRef, newSTRef, readSTRef)

apply :: (forall a. a -> a) -> Int
apply f = f 3

mapped :: [Int]
mapped = map apply [id]

total :: [Int] -> ST s Int
total l = do
  r <- newSTRef 0
  mapM_ (\x -> modifySTRef r (+ x)) l
  readSTRef r

composed :: [Int] -> Int
composed = runST . total

fine :: [Int] -> Int
fine l = runST (total l)

newtype Handler = Handler { handle :: forall a. Show a => a -> String }

handlers :: Maybe Handler
handlers = Handler <$> Just show

section :: (Int -> Int) -> Int
section = (`apply'` 1)
  where
    apply' :: (forall a. a -> a) -> Int -> Int
    apply' f = f

-- Here nothing says what the variable is.
empty :: [Int]
empty = map apply []

handlerless :: Maybe Handler
handlerless = Handler <$> Nothing
