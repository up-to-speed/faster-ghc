{-# LANGUAGE Arrows #-}
module CommandWithTypeInDo where

import Control.Arrow

a :: Arrow a => a Int Int -> a Int Int
a f = proc x -> do
  y <- (f -< x) :: Int
  returnA -< y
