{-# LANGUAGE PatternSynonyms, ViewPatterns #-}
module ParseEmptyBuilder where

pattern Id x <- (id -> x) where
