{-# LANGUAGE OverloadedRecordDot #-}
module ParseDotUpdate where

data P = P { a :: Q, c :: Int }
data Q = Q { b :: Int }

f :: P -> P
f r = (id r) { c = 3, a.b = r.a.b + 1 }
