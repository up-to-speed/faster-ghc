{-# LANGUAGE PartialTypeSignatures #-}
module PartialVariables where

f :: forall a b. a -> b -> _
f x y = [x, y]

g :: forall a. a -> _
g x = not x

h :: forall a. a -> _ -> Int
h x y = x + y
