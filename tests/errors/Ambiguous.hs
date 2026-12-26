module Ambiguous where

import Data.Maybe (fromMaybe)

readShow :: String -> String
readShow s = show (read s)

class Named a where
  title :: a -> String

instance Named Int where
  title = show

instance Named Bool where
  title = show

which :: String
which = title (fromMaybe undefined Nothing)

empty :: String
empty = show []

converted :: Int -> String
converted n = show (fromIntegral (toInteger n) `max` realToFrac 2)

folded :: Bool
folded = null mempty
