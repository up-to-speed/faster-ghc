module Applications where

import Data.Proxy

a = read @Int 3
b = show @Int 'c'
c = maxBound @Maybe
d = length @[] @Int @Bool [1]
e x = x where f = x @Int
g = fromIntegral @Int @Double 3.5
h :: Int
h = foldr @Int (+) 0 [1]
i = (\x -> x) @Int 3
j = Proxy @3 :: Proxy Int
