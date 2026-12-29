module OperatorTypes where

a :: Int
a = 1 + 2 ++ "x"

b :: Bool
b = not 3 == 4

c :: [Int]
c = map (+ 1) . filter even [1, 2, 3]

d :: String
d = show . length "abc"

e :: Int -> Bool
e x = x > 3 && x

f :: Maybe Int
f = Just . (+ 1) 3

g :: IO ()
g = putStrLn $ "a" ++ show 3 ++ 4

h :: [String]
h = words "a b" <> "c"

i :: Int
i = sum $ map length ["a", 'b']
