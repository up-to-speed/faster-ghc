{-# LANGUAGE Haskell2010, TypeApplications #-}

module TypeApplicationInPattern where

f (Just @Int x) = x
