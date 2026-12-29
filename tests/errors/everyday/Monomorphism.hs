module Monomorphism where

import Data.List

plus = (+)

shown = show

used :: Double
used = plus 1.5 2

count = genericLength

longer :: [a] -> [b] -> Bool
longer xs ys = count xs > count ys

both = (plus 1 2 :: Int, shown 'c')
