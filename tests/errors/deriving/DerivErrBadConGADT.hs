module DerivErrBadConGADT where

data T a where
  A :: T Int
  B :: T Bool
  deriving Show
