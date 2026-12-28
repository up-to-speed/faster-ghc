{-# LANGUAGE NoStarIsType, PolyKinds, KindSignatures #-}
module StarWithoutStarIsType where

import Data.Kind

data Fixed (f :: Type -> Type) = Fixed (f (Fixed f))

wrong :: Fixed Int -> Maybe Fixed
wrong x = x
