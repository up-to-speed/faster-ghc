-- needs: SafeOverlapInstances.hs
{-# LANGUAGE Safe, MultiParamTypeClasses, FlexibleInstances #-}

module UnsafeOverlap where

import safe SafeOverlapInstances

instance Convert [a] String where
  convert _ = "a list"

test :: String
test = convert ([1, 2] :: [Int])
