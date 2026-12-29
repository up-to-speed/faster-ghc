{-# LANGUAGE Haskell2010 #-}
module ExtensionsOffForall where

f :: forall a. a -> a
f x = x
