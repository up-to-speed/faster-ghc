module KindWrong where

a :: Maybe
a = Nothing

b :: Int Int
b = 3

c :: Either Int -> Int
c _ = 3

type Pair = (,) Int

d :: Pair
d = (1, 2)

data T f = T (f Int)

e :: T Int
e = undefined

f :: Functor Maybe => Int
f = 3

g :: Functor (Either Int Int) => Int
g = 3

instance Functor Int where
  fmap = undefined

instance Show Maybe where
  show = undefined

class Monad m => Store m where
  load :: m

h :: Show -> Int
h = undefined

type Alias a = [a]

i :: Alias
i = []
