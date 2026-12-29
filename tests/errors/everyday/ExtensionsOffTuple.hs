{-# LANGUAGE Haskell2010 #-}
module ExtensionsOffTuple where

f = map (, 3) [1, 2]
g x = if | x > 3 -> 1 | otherwise -> 2
