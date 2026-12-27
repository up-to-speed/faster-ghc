{-# LANGUAGE Arrows #-}

module IfCmdInFunAppCmd where

import Control.Arrow

f :: Bool -> ()
f = proc x -> (| id if x then returnA -< () else returnA -< () |)
