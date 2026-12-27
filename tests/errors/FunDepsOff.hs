{-# LANGUAGE Haskell2010, MultiParamTypeClasses #-}
module FunDepsOff where

class C a b | a -> b where
  op :: a -> b
