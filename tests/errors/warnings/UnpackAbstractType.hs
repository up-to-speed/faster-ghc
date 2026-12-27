module UnpackAbstractType where

data T a = MkT {-# UNPACK #-} !(T a) {-# UNPACK #-} !(Int -> Int)
