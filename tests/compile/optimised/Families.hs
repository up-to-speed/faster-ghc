{-# OPTIONS_GHC -O #-}
{-# LANGUAGE TypeFamilies, DeriveGeneric, DefaultSignatures, FlexibleContexts, FlexibleInstances, ScopedTypeVariables #-}
-- | Constructors of data families, default methods with coercions from another package, and dictionaries of which only one method is used.
module Families (Name(..), Blob(..), Entry(..), Boxes(..), Boxed(..), depth, deepest, sameBox, ordered, pairUp) where

import Control.DeepSeq (NFData)
import Data.Data (Data, gmapQ, toConstr)
import Data.List (maximumBy, sortOn)
import Data.Ord (comparing)
import GHC.Generics (Generic)

newtype Name = Name { unName :: String } deriving (Show, Eq, Ord, Generic)
data Blob = Blob { blobName :: Name, blobParts :: [(String, Int)], blobSize :: !Int } | Empty deriving (Show, Eq, Generic)

-- The default method goes through a data family of the package deepseq.
instance NFData Name
instance NFData Blob

class Boxes a where
  data Boxed a
  box :: a -> Boxed a
  unbox :: Boxed a -> a
  measure :: Boxed a -> Int
  measure _ = 1

instance Boxes Int where
  newtype Boxed Int = BInt Int
  box = BInt
  unbox (BInt n) = n

instance (Boxes a, Boxes b) => Boxes (a, b) where
  data Boxed (a, b) = BPair !(Boxed a) (Boxed b)
  box (a, b) = BPair (box a) (box b)
  unbox (BPair a b) = (unbox a, unbox b)
  measure (BPair a b) = measure a + measure b

instance Boxes a => Boxes [a] where
  data Boxed [a] = BNil | BCons { headBox :: Boxed a, tailBox :: Boxed [a] }
  box = foldr (BCons . box) BNil
  unbox BNil = []
  unbox (BCons x r) = unbox x : unbox r
  measure BNil = 0
  measure (BCons x r) = measure x + measure r

data Entry a = Entry a Int | Group [Entry a] deriving (Show, Eq, Ord)

depth :: Data a => a -> Int
depth x = 1 + maximum (0 : gmapQ depth x)

deepest :: [(String, [Either Int (Maybe Char)])] -> (Int, String)
deepest l = (depth l, show (map toConstr l))

sameBox :: (Eq a, Boxes a, Boxes b) => [(a, b)] -> b -> Bool
sameBox l b = case box (map (\(a, _) -> (a, b)) l) of
  BCons (BPair x _) r -> all (\(a, _) -> a == unbox x) (unbox r)
  BNil -> measure (box b) > 0

ordered :: [Entry (Int, Char)] -> Entry (Int, Char)
ordered l = maximumBy (comparing (\e -> (e, size e))) (sortOn size l) where { size (Entry _ n) = n; size (Group g) = sum (map size g) }

pairUp :: [Int] -> Boxed [(Int, Int)]
pairUp l = box (zip l (drop 1 l))
