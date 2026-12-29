module ClassTypes where

class Shape a where
  area :: a -> Double
  scale :: Double -> a -> a

data Square = Square Double
data Circle = Circle Int

instance Shape Square where
  area (Square s) = show s
  scale (Square s) k = Square (s * k)

instance Shape Circle where
  area (Circle r) = 3 * r * r

instance Ord Circle where
  compare (Circle a) (Circle b) = compare a b

instance Monad Maybe' where
  Nothing' >>= _ = Nothing'
  Just' x >>= f = f x

data Maybe' a = Nothing' | Just' a

instance Functor Maybe' where
  fmap f (Just' x) = Just' x
  fmap _ Nothing' = Nothing'

instance Applicative Maybe' where
  pure = Just'

instance Semigroup Int where
  (<>) = (+)

instance Num a => Num (Maybe' a) where
  fromInteger n = Just' n
