module KindSynonymsInValues where

import Data.Kind (Constraint, Type)

type Sort = Type
type Signature = (Sort -> Type) -> Sort -> Type
type Rule = Constraint

wrong :: forall (l :: Sort) (f :: Signature) (a :: Type). f Maybe l -> a -> l
wrong _ x = x

partial :: forall (l :: Sort) (r :: Rule). r => l -> _
partial x = x && True

data Some (c :: Sort -> Rule) = forall (a :: Sort). c a => Some a

open :: Some Show -> Bool
open (Some a) = a
