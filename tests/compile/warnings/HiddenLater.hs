-- GHC counts the lines of the file itself for this warning, whatever a marker before it says.
module HiddenLater (value) where

{-# LINE 40 "Elsewhere.hs" #-}
value :: String
value = "x" -- ‮reversed‬
