{-# LANGUAGE GADTs #-}
-- | A match makes a type more precise, and only then there is an instance for it. GHC asks of every variable in this instance's evidence whether it is evidence itself. For a type
-- variable that is a look at its kind, `Nat` here, which nothing else needs. It does that after it has solved what the other alternatives need.
module Evidence where
import Kinds

first :: Of s -> Int
first s = case s of { OfBits _ -> use s; OfPlain -> 1 }

second :: Of s -> Int
second s = case s of { OfBits _ -> 3; OfPlain -> use s }

after :: [Int] -> Int -> [Int]
after xs n = let k = n + 1 in map (+ k) xs
