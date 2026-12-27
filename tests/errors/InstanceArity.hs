{-# LANGUAGE MultiParamTypeClasses #-}
module InstanceArity where

class C a b

instance C Int
instance Show Int Bool
instance Show
instance C Int Bool Char
