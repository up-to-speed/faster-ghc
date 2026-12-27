-- | What another module passes on
module Part where

import Data.Char (toUpper)

-- | Early in the alphabet
apple :: Int -> Int
apple n = n + 1

-- | Late in it
zebra :: String -> String
zebra = map toUpper

data Fruit = Pear | Plum { stones :: Int }
