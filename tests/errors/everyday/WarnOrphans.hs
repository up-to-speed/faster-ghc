-- flags: -Wall -Wcompat
module WarnOrphans where

import Data.Monoid

instance Show (a -> b) where
  show _ = "function"

instance Num a => Semigroup (Maybe' a) where
  a <> _ = a

instance Num a => Monoid (Maybe' a) where
  mempty = Nothing'
  mappend = (<>)

data Maybe' a = Nothing' | Just' a

instance Functor Maybe' where
  fmap _ Nothing' = Nothing'

instance Applicative Maybe' where
  pure = return
  _ <*> _ = Nothing'

instance Monad Maybe' where
  return = Just'
  _ >>= _ = Nothing'

listy :: [a] -> Int
listy = getSum . foldMap (const 1)
