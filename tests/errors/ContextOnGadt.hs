{-# LANGUAGE GADTs, DatatypeContexts #-}
module ContextOnGadt where

data Eq a => T a where
  MkT :: a -> T a

newtype Show a => N a where
  MkN :: a -> N a
