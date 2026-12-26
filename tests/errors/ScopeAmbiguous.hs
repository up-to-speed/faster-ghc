module ScopeAmbiguous where

import Data.List
import Data.Map
import qualified Data.Map as M
import qualified Data.Set as M

lookup :: Int
lookup = 3

first :: [Int] -> [Int]
first xs = filter even xs

second :: M.Map Int Int
second = M.empty

third :: Int
third = lookup

fourth :: [Int] -> Int
fourth = foldr (+) 0

data Map = Map

fifth :: Map
fifth = undefined
