-- flags: -Wall
module WarnAll (run, Shape (..), describe) where

import Control.Monad
import Data.List
import Data.Maybe (fromMaybe, mapMaybe)
import qualified Data.Map as Map
import Data.Char

data Shape = Circle Double | Square Double | Point

describe :: Shape -> String
describe s = case s of
  Circle _ -> "circle"
  Square x | x > 3 -> "big"

unused :: Int
unused = 3

run :: Int -> IO ()
run n = do
  forM [1 .. n] print
  let n = 3
      m = 4
  mapM_ (\x -> print 3) [n]
  line <- getLine
  print (2 ^ 10)
  Just y <- return (Just 3)
  return ()

helper x = x + 1

area (Circle r) = pi * r * r
area (Square a) = a * a

lookAll :: [(Int, String)] -> [Int] -> [String]
lookAll env = mapMaybe (\k -> lookup k env)
