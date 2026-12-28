module Colors (Color (..), next) where

data Color = Red | Green | Blue deriving (Bounded, Enum, Eq, Show)

next :: Color -> Color
next c = if c == maxBound then minBound else succ c
