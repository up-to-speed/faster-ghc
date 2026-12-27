{-# LANGUAGE PatternSynonyms #-}
module ParsePatternWord where

match :: String -> String -> Bool
match pattern text = pattern == text
