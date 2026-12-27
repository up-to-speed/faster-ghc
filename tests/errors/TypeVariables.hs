module TypeVariables where

f :: Int -> Int
f x = (x :: a)

h = map @Int @Bool @Char

i = not @Int True

j = (\x -> x) @Int 3
