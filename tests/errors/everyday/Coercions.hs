module Coercions where

import Data.Coerce
import Data.Monoid
import qualified Data.Map as Map

newtype Age = Age Int
newtype Name = Name String

a :: [Int] -> [Age]
a = coerce

b :: Age -> Name
b = coerce

c :: Map.Map Age Int -> Map.Map Int Int
c = coerce

d :: [Int] -> Int
d = coerce . foldMap Sum

e :: Maybe Age -> Maybe Bool
e = coerce

f :: Functor f => f Age -> f Int
f = coerce
