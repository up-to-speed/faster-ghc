module Operators where

infixr 5 :+
infix 4 ===
infixl 4 =:=

data L = Int :+ L | Nil

(===), (=:=) :: Int -> Int -> Bool
a === b = a == b
a =:= b = a == b

one, two, three, four :: Bool
one = 1 == 2 == 3
two = 1 === 2 =:= 3
three = 1 == 2 /= 3
four = 1 < 2 == True

negative :: Int -> Int
negative x = x * -1

power :: Int -> Int
power x = x ^ - 2

section1, section2 :: Bool -> Bool
section1 = (1 == 2 ==)
section2 = (== 1 == 2)

section3 :: Int -> Int
section3 = (+ 1 `max` 2)

section4 :: Int -> Int
section4 = (- 2 `mod`)

section5 :: Int -> Int
section5 = (`mod` 2 + 3)

pattern1 :: L -> Int
pattern1 (a :+ b :+ Nil) = a
pattern1 (a : b :+ c) = 2

x `op` y : z = x

infixl 6 `op`

typeOp :: Either Int Int
typeOp = Left $ 1 $! 2 `seq` 3
