{-# LANGUAGE OverloadedRecordDot #-}
module ParseDotConstruct where

data P = P { a :: Q, c :: Int }
data Q = Q { b :: Int }

p :: P
p = P { c = 3, a.b = 1, a.b = 2 }
