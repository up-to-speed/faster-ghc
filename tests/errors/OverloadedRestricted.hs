module OverloadedRestricted where

f :: Num a => a
g :: Int
(f, g) = (1, 2)

h :: Show a => a -> String
k :: Show a => a -> String
[h, k] = [show, show]
