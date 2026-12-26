-- flags: -Wall -Werror
module Werror where

import Data.List

f :: Int -> Int
f x = 1

g (Just x) = x
