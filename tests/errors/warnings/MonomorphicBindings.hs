-- flags: -Wmonomorphism-restriction
module MonomorphicBindings where

plus = (+)

x :: Int
x = plus 1 2
