{-# LANGUAGE PatternSynonyms, ViewPatterns #-}
module ParseViewLambda where

pattern P x <- (view \ y -> x)
