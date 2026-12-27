-- flags: -Wall -fmax-pmcheck-models=0
module MaxPmCheckModelsReached where

data T = A | B

f :: T -> T -> Int
f A A = 1

g :: T -> T -> Int
g _ A = 1
g A A = 2
g A A = 3
g _ _ = 4
