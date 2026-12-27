module KindSynonyms where

import Data.Kind (Constraint, Type)

type Sort = Type
type Signature = (Sort -> Type) -> Sort -> Type
type Rule = Constraint

class Holds (a :: Sort)

kinds :: Holds Maybe => ()
kinds = ()

data Box (f :: Sort -> Sort) = Box

box :: Box Int -> Box Signature
box = undefined

type Apply (c :: Sort -> Rule) (a :: Sort) = c a

apply :: Apply Maybe Int => Int
apply = 1
