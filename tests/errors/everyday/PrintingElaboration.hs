-- flags: -fprint-expanded-synonyms -fprint-equality-relations -fprint-typechecker-elaboration
{-# LANGUAGE TypeFamilies #-}
module PrintingElaboration where

type Table = [(String, Int)]
type Env = Table

look :: Env -> Maybe Int
look env = lookup 3 env

type family F a
type instance F Int = Bool

same :: (F a ~ F b) => a -> b -> F a
same a b = a

wrong :: Table -> [(Int, String)]
wrong t = t
