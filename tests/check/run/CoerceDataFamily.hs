{-# LANGUAGE TypeFamilies, AllowAmbiguousTypes, RoleAnnotations #-}
-- `coerce` sees through the newtype instances of data families.
module Main where

import Data.Coerce (coerce)

newtype ViaList a = ViaList a

data family Box s a
newtype instance Box s (ViaList a) = BoxVia (Plain s a)
data Plain s a = Plain Int [a]
type role Plain nominal nominal

size :: Plain s a -> Int
size (Plain n _) = n

grow :: a -> Plain s a -> Plain s a
grow x (Plain n xs) = Plain (n + 1) (x : xs)

class Sized b a where
  sizeOf :: b s a -> Int
  add :: a -> b s a -> b s a

instance Sized Box (ViaList a) where
  sizeOf = coerce (size @_ @a)
  add = coerce (grow @a)

main :: IO ()
main = do
  let b = BoxVia (Plain 2 "ab") :: Box () (ViaList Char)
  print (sizeOf b, sizeOf (add (ViaList 'c') b))
  case coerce (add (ViaList 'c') b) :: Plain () Char of Plain _ s -> putStrLn s
