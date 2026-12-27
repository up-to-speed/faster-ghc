module DerivingFields where

data T = T

data U = U T deriving (Eq, Show)

data V a = V (a T) deriving (Eq, Ord)

data W = W { left :: Int -> Int, right :: IO Int } deriving (Show, Read)
