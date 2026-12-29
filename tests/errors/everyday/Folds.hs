module Folds where

import qualified Data.Map as Map
import Data.Foldable (for_, traverse_)
import Data.Traversable (for)

a :: Map.Map Int String -> IO ()
a m = for_ m $ \(k, v) -> putStrLn v

b :: [Int] -> IO [String]
b xs = for xs show

c :: [Int] -> IO ()
c xs = mapM print xs

d :: [Maybe Int] -> Maybe [Int]
d xs = traverse xs

e :: [IO Int] -> IO Int
e xs = sum <$> sequence_ xs

f :: Maybe [Int] -> Int
f xs = sum xs

g :: [[Int]] -> Int
g = foldr (\xs n -> xs + n) 0

h :: (Int, Int) -> Int
h p = maximum p + "1"
