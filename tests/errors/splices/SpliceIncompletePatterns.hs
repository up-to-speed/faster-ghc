{-# LANGUAGE TemplateHaskell #-}

module SpliceIncompletePatterns where

f = $(case Nothing of { Just x -> x })
