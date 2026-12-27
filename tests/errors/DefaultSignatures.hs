{-# LANGUAGE DefaultSignatures #-}
module DefaultSignatures where

class C a where
  op :: a -> Int
  default op :: Show a => a -> Bool
  op x = null (show x)

  two :: a -> b -> Int
  default two :: Show a => a -> Int -> Int
  two _ n = n

  {-# INLINE three #-}
  three :: a -> Int
