{-# OPTIONS_GHC -fno-show-valid-hole-fits #-}
module NoHoleFitsInPragma where

a :: Int -> Int
a x = _ x + _y
