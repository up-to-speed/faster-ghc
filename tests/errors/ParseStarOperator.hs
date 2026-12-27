module ParseStarOperator where

data T (f :: * -> *) = T (f Int)

f x = x * (x -> x)

g :: Int
g = 2 * 3 +
