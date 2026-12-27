module Main where

import Data.List (sort)
import Shape
import Point

main :: IO ()
main = print (sort (map area shapes), unit)
