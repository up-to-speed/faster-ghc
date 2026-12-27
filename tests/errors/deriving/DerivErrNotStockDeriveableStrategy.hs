{-# LANGUAGE DerivingStrategies #-}

module DerivErrNotStockDeriveableStrategy where

class Pretty a where
  pretty :: a -> String

data T = T
  deriving stock Pretty
