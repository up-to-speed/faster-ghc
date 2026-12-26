{-# LANGUAGE RoleAnnotations #-}
module Coerce where

import Data.Coerce (coerce)
import Data.Map (Map)
import Data.Ord (Down)
import Data.Monoid (Sum (..))

newtype Age = Age Int deriving Show

type role Box nominal
newtype Box a = Box [a]

fine :: [Age] -> [Int]
fine = coerce

keys :: Map Int Bool -> Map Age Bool
keys = coerce

boxed :: Box Int -> Box Age
boxed = coerce

down :: Down Int -> Int
down = coerce

different :: Int -> Bool
different = coerce

under :: Functor f => f Int -> f Age
under = coerce

summed :: Sum Int -> Age
summed = coerce
