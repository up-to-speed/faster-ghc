{-# LANGUAGE PatternSynonyms, GADTs, ViewPatterns #-}
module PatternSynonymGivens where

data Some where
  Some :: Show a => a -> Some

pattern Any :: () => Show a => a -> Some
pattern Any x <- Some x

-- The type that the pattern hides gets out.
open :: Some -> Int
open (Any x) = x

open' (Any x) = x

-- The pattern gives Show, not Eq.
same :: Some -> Bool
same (Any x) = x == x

data Rep a where
  IntRep :: Rep Int
  ListRep :: Rep a -> Rep [a]

pattern List :: () => a ~ [b] => Rep b -> Rep a
pattern List r <- ListRep r

pattern Small :: (Ord a, Num a) => a
pattern Small <- ((< 10) -> True)

headOf :: Rep a -> a -> Bool
headOf (List _) (x : _) = x
headOf IntRep Small = 'c'

small :: a -> Bool
small Small = True
small _ = False
