module RepresentationalEq where

import Data.Coerce
import Data.IORef

newtype Age = Age Int

f :: Maybe a -> Maybe b
f = coerce
