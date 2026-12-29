-- flags: -fpackage-trust -distrust-all-packages -Wunsafe -Wsafe
{-# LANGUAGE Haskell2010 #-}

module PackageTrustIgnoredOption where

import Data.List

f :: [Int] -> [Int]
f = sort
