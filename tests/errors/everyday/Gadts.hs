{-# LANGUAGE GADTs, KindSignatures #-}
module Gadts where

data Expr a where
  Lit :: Int -> Expr Int
  Truth :: Bool -> Expr Bool
  Add :: Expr Int -> Expr Int -> Expr Int
  If :: Expr Bool -> Expr a -> Expr a -> Expr a
  Pair :: Expr a -> Expr b -> Expr (a, b)
  First :: Expr (a, b) -> Expr a

eval :: Expr a -> a
eval (Lit n) = n
eval (Truth b) = b
eval (Add a b) = eval a && eval b
eval (If c t e) = if eval t then eval c else eval e
eval (Pair a b) = (eval b, eval a)
eval (First p) = eval p

ill :: Expr Int
ill = Add (Lit 1) (Truth True)

size e = case e of
  Lit _ -> 1
  Truth _ -> 1
  Add a b -> size a + size b

data Some where
  Some :: Show a => a -> Some

open :: Some -> a
open (Some x) = x

compareSome :: Some -> Some -> Bool
compareSome (Some a) (Some b) = a == b
