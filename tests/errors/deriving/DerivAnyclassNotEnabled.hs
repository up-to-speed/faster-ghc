{-# LANGUAGE DerivingStrategies #-}

module DerivAnyclassNotEnabled where

class Pretty a where
  pretty :: a -> String
  pretty _ = "?"

data T = T
  deriving anyclass Pretty
