module SafeImportsDisabled where

import safe Data.List

f :: [Int] -> [Int]
f = sort
