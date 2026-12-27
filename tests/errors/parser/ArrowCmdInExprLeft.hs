{-# LANGUAGE Arrows #-}

module ArrowCmdInExprLeft where

f a b = (a >- b, b -<< a)
