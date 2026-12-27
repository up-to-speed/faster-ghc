{-# LANGUAGE PatternSynonyms #-}
module ParsePatternWord2 where

match :: String -> String -> Bool
match p text = pattern == text
