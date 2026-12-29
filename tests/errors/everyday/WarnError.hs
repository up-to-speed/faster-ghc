-- flags: -Wall -Werror
module WarnError where

import Data.List

f x = 3

g :: Maybe a -> Int
g Nothing = 3
