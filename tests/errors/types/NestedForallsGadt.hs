module NestedForallsGadt where

data T where
  MkT :: Int -> forall a. a -> T
