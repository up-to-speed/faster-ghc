module MethodArguments where

data T = T Int

instance Eq T where
  T a == T b c = a == b
  T a /= b = \x -> a == x

instance Show T where
  show (T a) b = show a

class C a where
  op :: a -> Int
  op x y = 1

instance C T where
  op = 3
