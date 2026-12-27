module NewtypeConstructorNotInScope where

import Data.Coerce
import Data.Monoid (Sum)

f :: Sum Int -> Int
f = coerce
