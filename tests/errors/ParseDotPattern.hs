{-# LANGUAGE OverloadedRecordDot #-}
module ParseDotPattern where

data P = P { a :: Q, c :: Int }
data Q = Q { b :: Int }

f P { c = 1, a.b = x } = x
