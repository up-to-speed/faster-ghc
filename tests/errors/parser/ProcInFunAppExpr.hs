{-# LANGUAGE Arrows #-}

module ProcInFunAppExpr where

import Control.Arrow

f = runKleisli proc x -> returnA -< x
