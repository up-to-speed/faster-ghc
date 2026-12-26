-- | Children that a type or class doesn't have.
module ImportChildren where

import Data.Maybe (Maybe (Just, Nothin))
import Data.Functor (Functor (fmapp))
import Data.List.NonEmpty (NonEmpty (..), Nonempty (..))
import Data.Ord (Down (Down, getDown, getUp))
import Data.Maybe (Maybee (Just))
import GHC.Generics (Generic (Rep, from, to, too))

g :: Int
g = 1
