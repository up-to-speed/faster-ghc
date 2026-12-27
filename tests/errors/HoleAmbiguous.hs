module HoleAmbiguous where

f :: Bool -> String
f b = show (_g b 'c')

g = _ + 1
