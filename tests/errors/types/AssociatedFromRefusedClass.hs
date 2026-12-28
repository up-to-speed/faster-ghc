{-# LANGUAGE TypeFamilies #-}
module AssociatedFromRefusedClass where

class Container f where
  type Inside f
  empty :: f
  size :: f Int -> Int

first :: Inside [Int] -> Maybe (Inside Bool)
first = undefined
