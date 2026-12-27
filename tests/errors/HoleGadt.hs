{-# LANGUAGE GADTs #-}
module HoleGadt where

data E a where
  N :: Int -> E Int
  B :: Bool -> E Bool
  P :: Show b => b -> E a -> E (a, b)

eval :: E a -> a
eval (N n) = _
eval (B b) = b
eval (P b e) = (eval e, _snd)
