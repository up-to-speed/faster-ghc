-- flags: -Wall
module InaccessibleRhs where

data T = A | B

f :: T -> T -> Int
f _ A = 1
f A A = 2
f _ _ = 3
