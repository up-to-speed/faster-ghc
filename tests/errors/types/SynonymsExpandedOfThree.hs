{-# OPTIONS_GHC -fprint-expanded-synonyms #-}
module SynonymsExpandedOfThree where

type Name = String
type Names = [Name]
type Table k = [(k, Names)]

a :: Table Name -> Maybe Int
a t = t

b :: Table Int -> Table Name
b t = t

c :: Name -> Names
c n = n

d :: (Int, Names) -> Either Names Bool
d x = Left (fst x)
