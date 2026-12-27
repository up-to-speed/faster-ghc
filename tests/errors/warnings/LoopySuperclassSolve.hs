{-# LANGUAGE UndecidableInstances #-}

module LoopySuperclassSolve where

class A f
class A f => B f g

instance B f f => B f (h k)
