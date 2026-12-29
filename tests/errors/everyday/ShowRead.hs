module ShowRead where

data Color = Red | Green

data Tree a = Leaf | Node (Tree a) a (Tree a)

display :: Color -> String
display c = "color " ++ show c

same :: Color -> Color -> Bool
same a b = a == b

ordered :: Tree Int -> Tree Int -> Bool
ordered a b = a < b

function :: String
function = show (+ 1)

parsed :: String -> String
parsed s = show (read s)

printed :: IO ()
printed = print Leaf

unread :: Color
unread = read "Red"

shownTwice :: a -> String
shownTwice x = show x ++ show [x]

all4 :: [Color]
all4 = [minBound ..]
