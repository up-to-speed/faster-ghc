-- flags: -fno-show-valid-hole-fits -fmax-relevant-binds=2 -fno-diagnostics-show-caret -ferror-spans
module PrintingShort where

f :: Int -> Int -> Int -> String
f a b c = a + b
  + c

g x y z = x + "a" + y

h :: Int -> String
h n = _ n
