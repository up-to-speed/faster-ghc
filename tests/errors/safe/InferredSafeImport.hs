-- flags: -Winferred-safe-imports
-- needs: Plain.hs
{-# LANGUAGE Safe, Haskell2010 #-}

module InferredSafeImport where

import Plain

f :: Int
f = plain
