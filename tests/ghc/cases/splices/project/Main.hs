module Main where

import Alone
import Noted
import Uses

main :: IO ()
main = do
  putStrLn place
  print (both (1, 2), cube 2, shapes, one + three, said, isLong "long", size, counted)
  putStr note
  putStrLn welcome
