{-# LANGUAGE PatternSynonyms, ViewPatterns #-}
module ParseOtherBuilder where

pattern Positive :: Int -> Int
pattern Positive n <- (positive -> Just n) where
  Positve n
    | n > 0 = n
    | otherwise = error "not positive"

positive :: Int -> Maybe Int
positive n = if n > 0 then Just n else Nothing
