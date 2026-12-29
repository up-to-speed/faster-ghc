-- flags: -fpackage-trust -distrust-all-packages -Wunsafe
{-# LANGUAGE Trustworthy, Haskell2010 #-}

module UnsafeForPackage where

import Data.List

f :: [Int] -> [Int]
f = sort
