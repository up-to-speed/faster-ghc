-- flags: -Wall
{-# LANGUAGE DuplicateRecordFields #-}

module AmbiguousRecordUpdate where

data S = MkS { size :: Int }
data T = MkT { size :: Int }

f :: S -> S
f e = (e :: S) { size = 3 }

g :: T -> T
g e = e { size = 4 } :: T
