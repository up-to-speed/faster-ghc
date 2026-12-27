module ParseKindSignatures where

import Data.Kind (Type)

type A, (:+), C :: Type -> Type

data A a = A
