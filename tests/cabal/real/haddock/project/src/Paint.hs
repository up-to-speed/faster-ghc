{-# LANGUAGE TypeFamilies #-}
-- | The main module. It gives 'mix' and everything of "Paint.Colour".
module Paint
  ( -- * Mixing
    mix
  , Mixable(..)
    -- * Colours
  , module Paint.Colour
    -- * Names
  , names
  ) where

import qualified Data.Map as M
import Data.List.Split (splitOn)
import Inner (Weight(..), heavier)
import Paint.Colour
import Paint.Hidden (half)

-- | What can be mixed.
class Mixable a where
  -- | What comes out.
  type Mixed a
  -- | Mixes two of them, see also 'Data.Map.Map'.
  blend :: a -> a -> Mixed a

instance Mixable Colour where
  type Mixed Colour = Colour
  blend = mix

-- | Mixes two colours.
--
-- >>> mix (Colour 0 0 0) (Colour 2 2 2)
-- Colour {red = 1, green = 1, blue = 1}
mix
  :: Colour -- ^ the first
  -> Colour -- ^ the second
  -> Colour -- ^ what is between them
mix a b = Colour (half (red a) (red b)) (half (green a) (green b)) (half (blue a) (blue b))

-- | The names in a text with commas, and how often each one is there.
names :: String -> M.Map String Int
names t = M.fromListWith (+) [(n, 1) | n <- splitOn "," t]

-- | Not exported, so it isn't documented.
unused :: Weight -> Weight -> Bool
unused = heavier
