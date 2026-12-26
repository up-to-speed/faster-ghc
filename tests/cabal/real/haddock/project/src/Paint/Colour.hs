-- |
-- Module      : Paint.Colour
-- Description : Colours
-- Stability   : experimental
--
-- Colours have three parts.
module Paint.Colour where

-- | A colour.
data Colour = Colour
  { red :: Int -- ^ how red it is
  , green :: Int -- ^ how green
  , blue :: Int
  } deriving (Eq, Ord, Show)

-- | Nothing at all.
black :: Colour
black = Colour 0 0 0

white :: Colour
white = Colour 255 255 255
