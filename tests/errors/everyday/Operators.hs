module Operators where

import Data.Function ((&))

infixl 6 |>

(|>) :: a -> (a -> b) -> b
x |> f = f x

infixr 6 <|

(<|) :: (a -> b) -> a -> b
f <| x = f x

a = succ <| 3 |> pred
b = 1 == 2 == 3
c = [1, 2] & map (+ 1) $ 3
d = - 1 `mod` - 2
e = (subtract 1 .) . (+)
f = (1 -) . (- 1)
g = 1 `div` 2 `foo` 3
