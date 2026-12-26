{-# LANGUAGE PatternSynonyms, ViewPatterns #-}
-- | With @-fdicts-cheap@ a function gets one more argument when only dictionaries are made before it. Also the order of several @COMPLETE@ pragmas.
module Cheap (member, spread, pattern Coiled, pattern Straight, pattern Any) where

import Data.List (sort)

member :: (Ord a, Show a) => [a] -> a -> Bool
member xs = \x -> show (Just x) `elem` shown && x `elem` sorted
  where
    shown = map (show . Just) xs
    sorted = sort xs

class Spread f where
  spread :: (Ord a) => f a -> Int -> [a]

instance Spread [] where
  spread = go
    where go :: Ord [b] => [b] -> Int -> [b]
          go xs n = if [xs] > [] then take n xs else []

instance (Spread f) => Spread (Wrap f) where
  spread (Wrap x) = let y = spread x in \n -> y (n + 1)

newtype Wrap f a = Wrap (f a)

pattern Coiled :: Int
pattern Coiled <- ((> 9) -> True)
{-# COMPLETE Coiled #-}

pattern Straight :: Int
pattern Straight <- ((<= 9) -> True)
{-# COMPLETE Straight #-}
{-# COMPLETE Coiled, Straight #-}

pattern Any :: a
pattern Any <- _
{-# COMPLETE Any #-}
