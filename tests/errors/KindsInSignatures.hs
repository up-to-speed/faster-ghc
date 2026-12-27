module KindsInSignatures where

import Data.Map (Map)

f :: Maybe -> Int
f _ = 1

g :: Map Int -> Int
g _ = 1

h :: Int Bool
h = undefined

i :: Maybe Int Int
i = Nothing

j :: Either Int -> Maybe Either
j = undefined

k :: Int
k = True
