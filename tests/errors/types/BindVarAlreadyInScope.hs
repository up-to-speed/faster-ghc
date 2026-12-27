{-# LANGUAGE TypeAbstractions #-}

module BindVarAlreadyInScope where

f :: forall a. Monoid a => Maybe a -> a
f (Just @a x) = x
f Nothing = mempty
