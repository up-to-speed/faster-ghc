{-# LANGUAGE RoleAnnotations #-}
module RoleAnnotations where

type role T nominal nominal
data T a = T a

type role U phantom
data U a = U a

type role C representational
class C a where
  op :: a -> a

type role S nominal
type S a = [a]

type role V _ nominal
data V a b = V a b
