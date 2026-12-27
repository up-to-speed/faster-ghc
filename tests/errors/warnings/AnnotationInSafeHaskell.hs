{-# LANGUAGE Safe #-}
module AnnotationInSafeHaskell where

{-# ANN f "note" #-}
f :: Int
f = 1
