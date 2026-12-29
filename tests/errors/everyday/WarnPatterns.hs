-- flags: -Wall -Wincomplete-uni-patterns -Wincomplete-record-updates
module WarnPatterns where

data Tree a = Leaf | Node (Tree a) a (Tree a)

data Cmd = Push Int | Pop | Add | Jump { target :: Int, cond :: Bool }

depth :: Tree a -> Int
depth (Node l _ r) = 1 + max (depth l) (depth r)

step :: Cmd -> [Int] -> [Int]
step (Push n) s = n : s
step Pop (_ : s) = s
step Add (a : b : s) = a + b : s

retarget :: Cmd -> Cmd
retarget c = c { target = 3 }

both :: Maybe Int -> Maybe Int -> Int
both (Just a) (Just b) = a + b
both Nothing Nothing = 0

never :: Bool -> Int
never True = 1
never False = 2
never _ = 3

twice :: Int -> Int
twice 0 = 0
twice 0 = 1
twice n = n

lambda :: Maybe a -> a
lambda = \(Just x) -> x

bound :: [a] -> a
bound xs = x where (x : _) = xs

strings :: String -> Int
strings "a" = 1
strings "b" = 2

tuples :: (Bool, Bool) -> Int
tuples (True, _) = 1
tuples (_, True) = 2

guards :: Int -> Int
guards n | n > 0 = 1
         | n < 0 = 2
