{-# LANGUAGE PatternSynonyms #-}

module PatSynExistentialInResult where

pattern P :: () => forall x. x -> Maybe x
pattern P x = Just x
