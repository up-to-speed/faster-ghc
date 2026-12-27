module CommonFieldResultTypeMismatch where

data T a where
  A :: { size :: Int } -> T Int
  B :: { size :: Int } -> T Bool
