{-# LANGUAGE DerivingVia, StandaloneDeriving #-}
-- The variable in the message belongs to the type behind `via`.
module DerivingViaKind where

import GHC.Generics (Rec1)

class Walk f where
    walk :: (a -> b) -> f a -> f b

newtype Mapped f a = Mapped (f a)

instance Functor f => Walk (Mapped f) where
    walk f (Mapped x) = Mapped (fmap f x)

deriving via (Mapped (Rec1 f)) instance Walk (Rec1 f)
