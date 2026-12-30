-- Clauses that don't fit into one line of a warning.
module Wide (height) where

data Wide
  = Wide (Maybe Int) Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int
  | Narrow Int

height :: Bool -> Wide -> Int
height True (Wide Nothing _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _) = 1
height _ (Wide _ first _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _) = first
height True (Wide (Just _) _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _) = 2
height _ (Narrow n) | n > 0 = n
height _ (Wide Nothing _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ second _) | second > 0 = second
