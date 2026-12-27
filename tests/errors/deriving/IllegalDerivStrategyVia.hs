module IllegalDerivStrategyVia where

newtype Age = Age Int
  deriving Show via Int
