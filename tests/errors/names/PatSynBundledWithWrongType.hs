{-# LANGUAGE PatternSynonyms #-}
module PatSynBundledWithWrongType (T (P)) where

data T = T

pattern P :: a -> Maybe a
pattern P x = Just x
