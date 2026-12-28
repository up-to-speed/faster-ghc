module Main (main) where

import Shapes (area, greeting)
import System.Environment (getArgs)
import System.Exit (exitFailure)

main :: IO ()
main = do
    args <- getArgs
    text <- greeting
    putStrLn ("The area is " ++ show (area 2 21) ++ ", and the data file has " ++ show (length text) ++ " characters")
    if area 2 21 == 42 && notElem "--fail" args then pure () else exitFailure
