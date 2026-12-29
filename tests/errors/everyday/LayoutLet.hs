module LayoutLet where

f :: Int -> Int
f x =
  let y = x + 1
     z = y * 2
  in y + z
