-- flags: -Wall
{-# LANGUAGE PatternSynonyms #-}
module MissingPatSynSig (pattern P, pattern Q) where

pattern P x = Just x

pattern Q <- (_, True)
