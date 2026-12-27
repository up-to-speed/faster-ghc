module ParseTypeSplice where

f :: Int -> $(t) Int -> Int
f = undefined
