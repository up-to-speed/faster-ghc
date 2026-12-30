module Colours (Colour (..), Paint (Paint, tint), mix, Maybe (..)) where

data Colour = Red | Green | Blue
    deriving (Eq, Ord, Enum, Show)

data Paint = Paint { tint :: Colour, thickness :: Int }

mix :: Colour -> Colour -> Colour
mix a b = max a b
