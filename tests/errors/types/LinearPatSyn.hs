{-# LANGUAGE PatternSynonyms, LinearTypes #-}

module LinearPatSyn where

pattern P :: a %1 -> Maybe a
pattern P x = Just x
