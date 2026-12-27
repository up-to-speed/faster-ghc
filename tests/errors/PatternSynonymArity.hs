{-# LANGUAGE PatternSynonyms #-}
module PatternSynonymArity where

pattern E :: Int -> Maybe Int
pattern E x y <- Just (x, y)

b = E 1 2

f (E x) = x
