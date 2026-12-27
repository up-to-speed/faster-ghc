{-# LANGUAGE Arrows #-}

module LetCmdInFunAppCmd where

import Control.Arrow

f :: Bool -> ()
f = proc x -> (| id let y = x in returnA -< () |)
