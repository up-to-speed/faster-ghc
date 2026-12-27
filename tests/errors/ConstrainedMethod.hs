{-# LANGUAGE Haskell2010, NoMultiParamTypeClasses #-}
-- | The type of a method says more about the class's own variable.
module ConstrainedMethod where

class Shape a where
  area :: a -> Double
  same :: Eq a => a -> a -> Bool
