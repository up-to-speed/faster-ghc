module SameNameOtherPackage where

import Prelude hiding (Maybe (..), Either)
import qualified Prelude
import qualified Data.Map as Map

data Maybe a = Nothing | Just a

data Map k v = Map

type Either = Maybe

first :: Prelude.Maybe a -> Int
first Nothing = 0
first _ = 1

second :: Maybe Int
second = lookup 'a' [('a', 1)]

third :: Map Int Bool -> Int
third m = Map.size m

fourth :: Map.Map Int (Maybe Int) -> Map.Map Int (Prelude.Maybe Int)
fourth m = m
