module MisplacedSpecialiseInClass where

class Shape a where
  scale :: Num b => b -> a -> a
  scale _ x = x
  {-# SPECIALISE scale :: Int -> a -> a #-}
