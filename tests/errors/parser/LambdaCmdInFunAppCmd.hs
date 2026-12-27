{-# LANGUAGE Arrows #-}

module LambdaCmdInFunAppCmd where

import Control.Arrow

f :: () -> ()
f = proc () -> (| id \() -> () >- returnA |) ()
