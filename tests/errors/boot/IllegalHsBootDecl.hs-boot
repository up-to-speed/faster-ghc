module IllegalHsBootDecl where

f :: Int
f = 1

data T = T

instance Show T where
  show _ = "T"
