-- | A module that exports all of its own besides some things by name
module Whole
  ( -- * By name
    zoo, Kind (Small), (<?>)
    -- * The rest
  , module Whole
    -- * Of others
  , module Part
  , module M
  ) where

import qualified Data.List as L
import Data.Maybe as M (fromMaybe, mapMaybe)
import Part hiding (stones)

infixl 4 <?>

-- | Maybe the left one
(<?>) :: Maybe a -> a -> a
m <?> d = fromMaybe d m

-- | How big
data Kind = Small | Big { size :: Int, weight :: Double }

class Animal a where
  noise :: a -> String
  legs :: a -> Int

-- | All of them
zoo :: [String]
zoo = L.sort ["ape", "bear"]

apes, bears :: Int
apes = apple 1
bears = length (zebra "x")
