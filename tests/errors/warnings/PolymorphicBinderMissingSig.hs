-- flags: -Wmissing-local-signatures
module PolymorphicBinderMissingSig where

f :: Int -> (Int, Bool)
f x = (g x, g True)
  where g y = y
