{-# LANGUAGE TypeFamilies #-}
-- | Has the instances of the data family. A module that only imports `Message` hasn't read this one.
module Stored (Stored (..)) where

data family Stored a
newtype instance Stored Int = StoredInt [Int]
newtype instance Stored Bool = StoredBool [Bool]
