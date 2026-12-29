{-# LANGUAGE Haskell2010 #-}
module ExtensionsOffKind where

data P (a :: *) = P
type family F a
class C a b where c :: a -> b
