{-# LANGUAGE FunctionalDependencies #-}
module CoverageCondition where

class Mul a b c | a b -> c where
  (.*.) :: a -> b -> c

instance Mul Int Int Int where
  (.*.) = (*)

instance Mul a b c => Mul a [b] [c] where
  x .*. ys = map (x .*.) ys
