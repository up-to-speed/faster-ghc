-- flags: -Wmissing-import-lists
module NoExplicitImportList where

import Data.List

x :: Int
x = length (sort [1 :: Int])
