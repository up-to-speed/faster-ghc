{-# LANGUAGE Haskell2010, Trustworthy #-}
module MixedImports where

import safe Data.List (sort)
import qualified Data.List as L

x :: Int
x = 3
