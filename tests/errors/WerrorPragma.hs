{-# OPTIONS_GHC -Wall -Werror=unused-imports #-}
module WerrorPragma where

import Data.List

f :: Int -> Int
f x = 1

g (Just x) = x
