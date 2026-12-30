{-# LANGUAGE LinearTypes #-}
module ParseFieldMultiplicity where

data Pair a b = Pair { left %1 :: a, right :: b }
