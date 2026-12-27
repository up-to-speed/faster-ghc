module MissingFields where

data P = P { name :: String, age :: Int, tags :: [String] }
data Q = Q Int Bool

p, r :: P
p = P { name = "a" }
r = P {}

q :: Q
q = Q {}
