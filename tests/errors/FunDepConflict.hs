{-# LANGUAGE FunctionalDependencies #-}
module FunDepConflict where

class C a b | a -> b

instance C Int Bool
instance C Int Char
instance C [a] a
instance C [Int] Bool
