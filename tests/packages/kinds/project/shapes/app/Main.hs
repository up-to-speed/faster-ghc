module Main (main) where

import Colors (Color (Blue), next)
import Shapes (about, area, greeting)
import Shapes.Corners (corners)
import System.Environment (getArgs)

main :: IO ()
main = do
    args <- getArgs
    putStrLn about
    greeting >>= putStr
    print (area 6 7, corners "square", next Blue, args)
