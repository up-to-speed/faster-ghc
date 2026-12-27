module PatternArguments where

data T = A Int | B Int Int | C

f :: T -> Int
f (A x y) = x
f (B x) = x
f (C z) = z
f A = 0

g :: Maybe Int -> Int
g Just = 1
g (Nothing x) = x
g (Just _) = 2
