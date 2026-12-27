{-# LANGUAGE PatternSynonyms #-}
module PatSynBundledWithNonDataCon (C (P)) where

class C a

pattern P :: a -> Maybe a
pattern P x = Just x
