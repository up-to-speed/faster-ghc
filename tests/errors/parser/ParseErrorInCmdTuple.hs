{-# LANGUAGE Arrows #-}

module ParseErrorInCmdTuple where

import Control.Arrow

f = proc x -> (x, x)
