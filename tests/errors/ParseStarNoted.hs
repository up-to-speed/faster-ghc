module ParseStarNoted where

import qualified Data.List

data T (f :: * -> *) = T (f Int)

f x = !x
