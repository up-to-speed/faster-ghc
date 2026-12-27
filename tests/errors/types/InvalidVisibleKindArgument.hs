module InvalidVisibleKindArgument where

import Data.Kind

x :: Maybe @Type Int
x = Just 5

f :: Either @k Int Int
f = Left 1
