module A where

data T = T1 | T2 Int deriving (Eq, Show)

class Sized a where
  size :: a -> Int

instance Sized T where
  size = f

infixl 6 <+>

(<+>) :: Int -> Int -> Int
a <+> b = a + b

f :: T -> Int
f T1 = 0
f (T2 n) = n

g :: Int
g = 3
