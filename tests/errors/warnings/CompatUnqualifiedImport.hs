-- flags: -Wcompat-unqualified-imports
module CompatUnqualifiedImport where

import Data.List

f :: [Int] -> [Int]
f = sort
