{-# LANGUAGE TemplateHaskell #-}
-- | An exception in the code of a splice: its text, the place where it was called, and the splice.
module SpliceThrows where

answer :: Int
answer = 1 + $(error "no answer")
