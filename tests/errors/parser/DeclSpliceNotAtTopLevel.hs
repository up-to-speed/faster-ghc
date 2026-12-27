{-# LANGUAGE TemplateHaskell #-}

module DeclSpliceNotAtTopLevel where

f :: Int
f = x
  where
    $(return [])
    x = 1
