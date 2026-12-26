{-# LANGUAGE TypeFamilies #-}
-- | Families without parameters: their instances have no types that the hash of the family could depend on.
module Nullary where

data family Foo
data instance Foo = A | B Int

data family Bar
newtype instance Bar = N { unN :: Int }

data family Baz a
data instance Baz Int = C

type family Qux
type instance Qux = Int

size :: Foo -> Qux
size A = 0
size (B n) = n
