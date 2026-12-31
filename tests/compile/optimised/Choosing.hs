{-# OPTIONS_GHC -O #-}
module Choosing (Profunctor (..), Choice (..)) where

class Profunctor p where dimap :: (a -> b) -> (c -> d) -> p b c -> p a d

class Profunctor p => Choice p where right' :: p a b -> p (Either c a) (Either c b)

instance Profunctor (->) where dimap f g h = g . h . f

instance Choice (->) where right' = fmap
