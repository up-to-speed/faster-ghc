{-# LANGUAGE GADTs #-}
-- | Strict fields of function types. The pattern checker asks whether such a field can be empty. For that GHC works out the kinds of what the function takes and gives,
-- and only then the copies of the existential variables get their numbers.
module Strict where

data Step a where
  Step :: !(a -> b) -> !(Maybe a) -> Step b
  Done :: !(Maybe a) -> Step a

steps :: Step a -> Int
steps s = case s of
  Done _ -> 1
  Step _ _ -> 2

both :: Step a -> Step a -> [Int]
both (Done _) (Done _) = [1]
both (Step _ _) (Step _ (Just _)) = [2]
both _ _ = []
