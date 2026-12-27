module FieldTypes where

data T = A { x :: Int, y :: Bool } | B { x :: Bool, y :: Bool }

data U a where
  C :: { z :: a } -> U a
  D :: { z :: b } -> U [b]
  E :: { z :: Int } -> U Int
