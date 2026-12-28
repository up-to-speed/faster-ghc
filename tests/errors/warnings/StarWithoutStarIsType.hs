{-# LANGUAGE NoStarIsType, PolyKinds #-}
{-# OPTIONS_GHC -Wmissing-kind-signatures #-}
-- Warnings follow the module's own options, errors those of the command line (types/StarWithoutStarIsType).
module StarWithoutStarIsType where

newtype Fixed f = Fixed (f (Fixed f))

data Pair a b = Pair a b
