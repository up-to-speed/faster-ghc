{-# LANGUAGE Arrows #-}

module ParseErrorInCmdSection where

import Control.Arrow

f = proc x -> do
  y <- (x +)
  returnA -< y
