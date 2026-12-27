{-# LANGUAGE NoTraditionalRecordSyntax #-}

module IllegalTraditionalRecordPattern where

f (Just {}) = 1
