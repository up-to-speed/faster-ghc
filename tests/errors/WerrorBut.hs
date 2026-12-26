-- flags: -Wall -Werror -Wwarn=name-shadowing -Wwarn=unused-matches -fdiagnostics-color=always
module WerrorBut where

import Data.List

f :: Int -> Int
f x = 1

g (Just x) = x
