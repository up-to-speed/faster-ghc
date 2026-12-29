module MapMistakes where

import qualified Data.Map.Strict as Map
import Data.Map.Strict (Map)
import qualified Data.Set as Set

inventory :: Map String Int
inventory = Map.fromList [("a", 1), ("b", "2")]

-- key and map swapped
count :: String -> Map String Int -> Int
count k m = Map.findWithDefault 0 m k

-- Maybe forgotten
price :: String -> Int
price k = Map.lookup k inventory + 1

-- a list where a map is expected
grow :: Map String Int -> Map String Int
grow m = Map.insert "c" 3 [m]

-- the function's arguments
group :: [(String, Int)] -> Map String [Int]
group xs = Map.fromListWith (++) xs

-- a set isn't a map
keys :: Map String Int -> Set.Set String
keys m = Map.keys m

-- no Ord
newtype Key = Key String deriving Eq

byKey :: [(Key, Int)] -> Map Key Int
byKey xs = Map.fromList xs

folded :: Map String Int -> Int
folded = Map.foldrWithKey (\v acc -> v + acc) 0

altered :: Map String Int -> Map String Int
altered = Map.alter (+ 1) "a"

nested :: Map String (Map String Int) -> Maybe Int
nested m = Map.lookup "a" m >>= Map.lookup 3
