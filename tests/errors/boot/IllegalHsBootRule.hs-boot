module IllegalHsBootRule where

f :: Int -> Int

{-# RULES "f" forall x. f x = 1 #-}
