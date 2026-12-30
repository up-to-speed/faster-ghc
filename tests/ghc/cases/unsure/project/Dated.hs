{-# LANGUAGE CPP #-}
module Main (main) where

main :: IO ()
main = do
  putStrLn (if take 3 __DATE__ == "???" then "no date" else "a date")
  putStrLn (if take 3 __TIME__ == "???" then "no time" else "a time")
