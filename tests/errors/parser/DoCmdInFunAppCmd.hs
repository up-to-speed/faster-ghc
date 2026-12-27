{-# LANGUAGE Arrows #-}

module DoCmdInFunAppCmd where

import Control.Arrow

f :: () -> ()
f = proc x -> do { returnA -< x } x
