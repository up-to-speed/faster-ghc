module DerivErrNotStockDeriveable where

class Pretty a where
  pretty :: a -> String

data T = T
  deriving Pretty
