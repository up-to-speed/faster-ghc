{-# OPTIONS_GHC -fdefer-type-errors -Wno-deferred-type-errors #-}
-- | A constraint about a type variable. No instance is for another type of the same name, but GHC has read all instances of the class before it knows that.
module DeferredVariable where

add :: f Int -> f Int
add = fmap (+ 1)

later :: [Int] -> [Int]
later xs = let k = length xs in map (+ k) xs
