{-# LANGUAGE DataKinds #-}
-- | Lists whose types tell what is in them, and a class that finds an entry by its type.
module Entries where

import Data.Kind (Type)
import Data.Proxy
import GHC.TypeLits

data Entries (ts :: [Type]) where
  End :: Entries '[]
  (:.) :: t -> Entries ts -> Entries (t ': ts)
infixr 5 :.

instance Show (Entries '[]) where show End = "End"
instance (Show t, Show (Entries ts)) => Show (Entries (t ': ts)) where
  showsPrec d (t :. ts) = showParen (d > 5) (showsPrec 6 t . showString " :. " . showsPrec 5 ts)

class HasEntry (ts :: [Type]) (t :: Type) where entry :: Entries ts -> t
instance {-# OVERLAPPABLE #-} HasEntry ts t => HasEntry (other ': ts) t where entry (_ :. ts) = entry ts
instance {-# OVERLAPPING #-} HasEntry (t ': ts) t where entry (t :. _) = t

newtype Named (name :: Symbol) (ts :: [Type]) = Named (Entries ts)

below :: forall name ts us. HasEntry ts (Named name us) => Proxy name -> Entries ts -> Entries us
below _ ts = let Named us = entry ts :: Named name us in us
