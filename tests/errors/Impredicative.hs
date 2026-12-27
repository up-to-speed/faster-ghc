module Impredicative where

xs :: [forall a. a -> a]
xs = []

f :: Maybe (forall a. a) -> Int
f _ = 1

g :: Maybe (Show a => a) -> Int
g _ = 1
