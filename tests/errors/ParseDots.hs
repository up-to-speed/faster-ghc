module ParseDots where

data P = P { a :: Int, b :: Int }

f :: P -> P
f r = r { a = 1, .. }
