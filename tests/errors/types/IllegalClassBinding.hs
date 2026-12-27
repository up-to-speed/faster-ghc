module IllegalClassBinding where

class C a where
  x, y :: a
  (x, y) = undefined
