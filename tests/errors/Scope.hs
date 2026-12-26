module Scope (total, average) where

import Data.List (sortBy, intercalate)
import qualified Data.Map as Map
import Data.Char hiding (toUpper)
import Prelude hiding (lookup)

data Point = Point { pointX :: Int, pointY :: Int }

total :: [Int] -> Int
total xs = summ xs

average :: [Int] -> Int
average numbers = total number `div` lenght numbers

sorted :: [Int] -> [Int]
sorted = sortOn negate

upper :: String -> String
upper = map toUpper

found :: Map.Map Int Int -> Maybe Int
found m = Map.lookupp 1 m

wrong :: Map.Map Int Int -> Maybe Int
wrong m = Data.Map.lookup 1 m

unknown :: Int
unknown = Set.size undefined

origin :: Point
origin = Pointt 0 0

shifted :: Point -> Int
shifted p = pointZ p + x
  where y = pointX p

hidden :: Maybe Int
hidden = lookup 1 [(1, 2)]

operator :: Int
operator = 1 <+> 2

joined :: String
joined = intercalat ", " ["a", "b"]
