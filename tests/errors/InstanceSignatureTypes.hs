module InstanceSignatureTypes where

data T = T

instance Show T where
  show :: Int -> String
  show _ = "T"

instance Eq T where
  (==) :: a -> a -> Bool
  _ == _ = True
