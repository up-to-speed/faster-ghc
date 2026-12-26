module Main (main) where

import Data.IORef
import Data.List (sortOn)
import qualified Data.Map as Map
import System.Environment (getProgName)
import Text.Printf (printf)

data Shape = Circle Double | Square { side :: Double } | Named String Shape
  deriving (Show, Read, Eq, Ord)

area :: Shape -> Double
area s = case s of
  Circle r -> pi * r * r
  Square a -> a * a
  Named _ t -> area t

main :: IO ()
main = do
  total <- newIORef 0
  let shapes = [Named "big" (Circle 3), Square 2, read "Named \"small\" (Square {side = 0.5})"]
  mapM_ (\s -> modifyIORef' total (+ area s) >> print s) (sortOn area shapes)
  readIORef total >>= printf "%.3f\n"
  print (Map.toList (Map.fromListWith (++) [(length (show s), [s]) | s <- shapes]))
  name <- getProgName
  putStrLn (if null name then "no name" else "named")
