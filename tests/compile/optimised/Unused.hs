{-# OPTIONS_GHC -O #-}
{-# LANGUAGE KindSignatures, RankNTypes #-}
-- | Functions with an argument that they only hand to one that ignores it. The optimizer puts a text there that says its type.
module Unused (Builder (..), Holder (..), sizes, lengths) where

import Data.Kind (Type)

newtype Builder = Builder (forall (s :: Type). [s] -> Int -> [s])

data Holder (f :: Type -> Type) = Holder Int

ignore :: (forall (f :: Type -> Type). f Int -> Holder f -> Int) -> Int -> Int
ignore _ n = n + 1
{-# OPAQUE ignore #-}

sizes :: (forall (f :: Type -> Type). f Int -> Holder f -> Int) -> [Int] -> Int
sizes g xs = ignore g (sum xs) * 2 + length (show xs)
{-# NOINLINE sizes #-}

disregard :: Builder -> Int -> Int
disregard _ n = n + 1
{-# OPAQUE disregard #-}

lengths :: Builder -> [Int] -> Int
lengths b xs = disregard b (sum xs) * 3 + length (show xs)
{-# NOINLINE lengths #-}
