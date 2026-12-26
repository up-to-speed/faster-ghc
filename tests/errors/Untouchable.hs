{-# LANGUAGE GADTs #-}
module Untouchable where

data Expr a where
  IntE :: Int -> Expr Int
  BoolE :: Bool -> Expr Bool
  If :: Expr Bool -> Expr a -> Expr a -> Expr a
  Pair :: Expr a -> Expr b -> Expr (a, b)

eval :: Expr a -> a
eval (IntE n) = n
eval (BoolE b) = b
eval (If c t e) = if eval c then eval t else eval c
eval (Pair x y) = (eval x, eval x)

unsigned (IntE n) = n
unsigned (BoolE b) = b

data Some where
  Some :: Show a => a -> Some

open (Some x) = x

shown :: Some -> String
shown (Some x) = x
