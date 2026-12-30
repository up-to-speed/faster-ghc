{-# LANGUAGE PatternSynonyms #-}
-- | Nobody wrote the function that builds a value of a pattern synonym as such: GHC says of it that it stands at the start of a file named like the module.
module Builder (pattern P) where

pattern P :: Int -> Maybe Int
pattern P x <- Just x where
  P 1 = Just 2
  P 3 = Just 4
