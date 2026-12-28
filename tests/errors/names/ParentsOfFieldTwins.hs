{-# LANGUAGE DuplicateRecordFields #-}
-- `size` belongs to three types, but not to this one. GHC lists the types in the order in which it has met the names of their constructors.
module ParentsOfFieldTwins (Empty(size)) where

data Empty = Empty

data Tree = Node { size :: Int }

data Bag = Bag { size :: Integer }

data Array = Array { size :: Word }
