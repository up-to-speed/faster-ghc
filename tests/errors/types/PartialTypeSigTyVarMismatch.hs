{-# LANGUAGE PartialTypeSignatures #-}

module PartialTypeSigTyVarMismatch where

f :: forall b a. a -> b -> _
f x y = [x, y]
