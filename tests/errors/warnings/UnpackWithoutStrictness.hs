module UnpackWithoutStrictness where

data T = MkT {-# UNPACK #-} Int
