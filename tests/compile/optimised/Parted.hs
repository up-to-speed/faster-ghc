{-# OPTIONS_GHC -O #-}
-- | A `case` that only takes a strict field apart moves out of a lambda. What it leaves behind moves, too, as a binding of its own: with the type
-- that the `case` had, although the call inside has the same type in another form.
module Parted where

data Word2 = Word2 !Char !Int
data Pair = Pair !Bool !Word2

text :: Char -> Int -> String
text c n = replicate n c
{-# OPAQUE text #-}

add :: [Char] -> [Char] -> [Char]
add a b = a ++ b
{-# OPAQUE add #-}

shown :: Word2 -> [Char]
shown (Word2 c n) = text c n
{-# INLINE shown #-}

line :: Int -> Pair -> String -> String
line n (Pair b w) = if n > 11 then \x -> add (shown w) (add (inner b) x) else \x -> add (inner b) (add (shown w) x)

inner :: Bool -> [Char]
inner b = if b then "yes" else "no"
{-# OPAQUE inner #-}
