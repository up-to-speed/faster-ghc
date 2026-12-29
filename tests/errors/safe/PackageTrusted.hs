-- flags: -fpackage-trust -distrust-all-packages -trust base -trust containers -distrust containers
{-# LANGUAGE Safe, Haskell2010 #-}

module PackageTrusted where

import Data.List
import qualified Data.Map as M

f :: [Int] -> [Int]
f = sort

m :: M.Map Int Int
m = M.singleton 1 2
