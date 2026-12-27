-- flags: -fpackage-trust -distrust-all-packages
-- needs: UsesList.hs
{-# LANGUAGE Trustworthy, Haskell2010 #-}

module PackageNotTrusted where

import safe UsesList

f :: [Int] -> [Int]
f = sorted
