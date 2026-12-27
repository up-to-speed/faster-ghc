{-# LANGUAGE DeriveAnyClass, GeneralizedNewtypeDeriving #-}

module DerivingDefaults where

class Pretty a where
  pretty :: a -> String
  pretty _ = "?"

instance Pretty Int

newtype Age = Age Int
  deriving Pretty
