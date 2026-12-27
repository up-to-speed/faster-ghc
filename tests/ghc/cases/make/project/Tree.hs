module Tree where

import Leaf

data Tree = Fork Tree Tree | End Leaf

size :: Tree -> Int
size (Fork a b) = size a + size b
size (End l) = weight l
