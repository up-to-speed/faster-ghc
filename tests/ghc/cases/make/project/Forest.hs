module Forest where

import Leaf
import Tree

forest :: [Tree]
forest = [End Leaf, Fork (End Leaf) (End (Small (End Leaf)))]

total :: Int
total = sum (map size forest)
