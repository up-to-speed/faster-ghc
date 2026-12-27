module NestedForallsSpecialise where

newtype T a = MkT a

instance Show a => Show (T a) where
  {-# SPECIALISE instance forall. forall. Show (T Int) #-}
  show _ = "T"
