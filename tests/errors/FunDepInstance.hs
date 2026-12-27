{-# LANGUAGE FunctionalDependencies #-}
module FunDepInstance where

class Container f a | f -> a where
  empty :: f
  insert :: a -> f -> f
  toL :: f -> [a]

newtype Ints = Ints [Int]

instance Container Ints Int where
  empty = Ints []
  insert x (Ints l) = Ints (x : l)
  toL (Ints l) = l

bad :: Ints
bad = insert 'c' (empty :: Ints)

worse :: [Bool]
worse = toL (Ints [1, 2])

class Convert a b | a -> b where convert :: a -> b
instance Convert Int [Char] where convert = show
instance Convert Bool Int where convert b = if b then 1 else 0

both x = (convert (x :: Int) :: Int, convert True ++ "")
