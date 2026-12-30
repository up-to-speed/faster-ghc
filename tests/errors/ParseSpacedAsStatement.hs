module ParseSpacedAsStatement where

-- GHC goes on after the first error.
one = do
  s @ x <- [1]
  pure s

f x y @ z = 1
