-- flags: -Wall -Wextra -Wcompat -fshow-warning-groups -Werror=unused-matches
-- The groups of a warning stand behind its name.
module WarningGroups where

import Data.List

{-# WARNING old "use another one" #-}
old :: Int
old = 1

twice :: Int -> Int -> Int
twice x y = x * 2

lost = 3
