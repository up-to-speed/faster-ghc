{-# LANGUAGE Haskell2010, ScopedTypeVariables #-}

module CannotBindScopedTyVarInPatSig where

f x = let y :: a = x in y
