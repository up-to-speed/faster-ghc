{-# LANGUAGE PatternSynonyms, ExplicitNamespaces #-}
module Exports1
  ( module Data.List
  , module Exports1
  , module Data.Map
  , T (A, C, fieldd)
  , T2 (..)
  , notThere
  , f, g
  , U (A)
  , M.lookup
  , lookup
  , Maybe (Just, P)
  , Int (P)
  , Missing (..)
  , Missing2 (X)
  , pattern P
  , pattern Q
  , C (method, other)
  , K (method)
  , type (+++)
  ) where

import qualified Data.Map as M
import Data.Map (lookup)

data T = A | B { field :: Int }
type T2 = T
data U = U
f, g :: Int
f = 1
g = 2

class C a where method :: a
class K a where k :: a

pattern P :: Maybe Int
pattern P = Just 1
