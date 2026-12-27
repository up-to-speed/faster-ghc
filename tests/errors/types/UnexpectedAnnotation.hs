module UnexpectedAnnotation where

f :: {-# UNPACK #-} !Int -> Int
f x = x

g :: !Int -> Int
g x = x

data T = MkT [!Int] (Maybe {-# NOUNPACK #-} Int)
