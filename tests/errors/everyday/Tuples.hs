module Tuples where

a :: (Int, String, Bool)
a = (1, "x")

b :: (Int, String)
b = (1, "x", True)

c = fst (1, 2, 3)

d :: (Int, Int) -> Int
d = uncurry (\(x, y) -> x + y)

e = zip3 [1] [2]  :: [(Int, Int, Int)]

f :: ()
f = (())  ()

g (a, b) = a : b
h = g ('a', 'b')

i :: Either (Int, Int) (Int, Int, Int)
i = Left (1, 2, 3)
