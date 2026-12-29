{-# LANGUAGE ExistentialQuantification #-}
module Existential where

data Shape = forall a. Show a => Shape { inner :: a, size :: Int }

out (Shape x _) = x

unwrap :: Shape -> String
unwrap s = show (inner s)

update :: Shape -> Shape
update s = s { inner = 3 }

letBound :: Shape -> String
letBound s = let Shape x _ = s in show x

same :: Shape -> Shape -> Bool
same (Shape a _) (Shape b _) = show a == b

doBound :: Shape -> Maybe Int
doBound s = do
  let Shape _ n = s
  Shape y _ <- Just s
  return y
