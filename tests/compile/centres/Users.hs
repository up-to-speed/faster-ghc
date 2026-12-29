module Users where
import Centres

{-# SCC viaPair #-}
viaPair :: Int
viaPair = fst pair

{-# SCC table #-}
table :: [(Int, String)]
table = [(1, text), (number, shout text)]

pick :: R -> (Int, R)
pick r = (a, b)
  where
    {-# SCC a #-}
    a = one r
    b = let { {-# SCC c #-}; c = three r } in c

class Shape a where
  area :: a -> Int
  name :: a -> String

instance Shape R where
  {-# SCC area #-}
  area r = one r
  {-# SCC name #-}
  name = const text

newtype W = W Int
{-# SCC wrapped #-}
wrapped :: W
wrapped = W 3
