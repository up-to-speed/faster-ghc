{-# LANGUAGE Haskell2010 #-}
module ExtensionsOffBang where

f !x = x
g = 1_000
h x = x.y
i = show @Int 3
