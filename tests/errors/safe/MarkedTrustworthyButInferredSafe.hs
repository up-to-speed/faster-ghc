-- flags: -Wtrustworthy-safe
{-# LANGUAGE Trustworthy, Haskell2010 #-}

module MarkedTrustworthyButInferredSafe where

f :: Int
f = 1
