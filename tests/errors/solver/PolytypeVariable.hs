module PolytypeVariable where

f :: a -> (forall b. b -> b)
f x = x
