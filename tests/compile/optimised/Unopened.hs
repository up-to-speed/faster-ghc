{-# OPTIONS_GHC -O #-}
{-# LANGUAGE KindSignatures #-}
-- | A newtype and a class for `Unread` and `Used`, which read as little of them as GHC does.
module Unopened where

import Data.Typeable (Typeable)

-- The last argument of this type is a synonym. Whoever reads the newtype's coercion expands it, and only then reads `Shut`.
newtype Reader a = Reader { run :: Int -> Step a }
type Step = Shut Int
data Shut e a = Shut e | Open a

-- Whoever reads the type of the method opens the module of `Typeable`, which has instances of `Eq`, `Ord` and `Show`.
class Static (p :: * -> *) where
  static :: Typeable a => a -> p a
