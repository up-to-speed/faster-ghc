{-# OPTIONS_GHC -fdefer-type-errors -Wno-deferred-type-errors #-}
-- | A constraint without an instance. The message names instances that could match only if the constraint has ambiguous variables, and GHC reads an instance's types only when it needs them.
module Deferred where
import Converts

none :: Int -> String
none n = show (\ x -> x + n)

wrong :: Bool -> [Int]
wrong b = convert b

later :: [Int] -> [Int]
later xs = let k = length xs in map (+ k) xs
