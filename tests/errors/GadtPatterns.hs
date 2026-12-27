{-# LANGUAGE Arrows, GADTs #-}
module GadtPatterns where

data T a where
  I :: Int -> T Int
  B :: Bool -> T Bool

f :: T a -> a
f ~(I x) = x

g :: T a -> a
g t = let I x = t in x

data E = forall a. Show a => E a

h :: E -> String
h e = let E x = e in show x

j e = case e of E x -> x
