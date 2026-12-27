-- flags: -Wall
{-# LANGUAGE GADTs #-}

module UnusedQuantifiedTypeVar where

data S = forall a. MkS

data W where
  MkW :: forall a b. a -> W

f :: forall a. Int
f = 3
