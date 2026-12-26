-- flags: -Wall -Werror=unused-imports
module WerrorOne where

import Data.List

f :: Int -> Int
f x = 1

g (Just x) = x
