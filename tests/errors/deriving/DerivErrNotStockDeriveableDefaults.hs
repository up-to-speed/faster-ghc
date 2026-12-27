module DerivErrNotStockDeriveableDefaults where

class Pretty a where
  pretty :: a -> String
  pretty _ = "?"

data T = T
  deriving Pretty
