{-# LANGUAGE TypeOperators #-}
module ParseTypeOperator where

data a :+: b = L a | R b

f :: ( :+: Int) -> Int
f _ = 1
