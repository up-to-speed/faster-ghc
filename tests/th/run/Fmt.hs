{-# LANGUAGE QuasiQuotes #-}
module Main (main) where

import PyF

greet :: String -> Int -> String
greet name n = [fmt|Hello {name}, you are {n:03} years old|]

data Shape = Circle Double | Square Double

describe :: Shape -> String
describe s = case s of
  Circle r -> [fmt|circle of area {pi * r * r:.2f}|]
  Square a -> [fmt|square of area {a * a:.1f} ({side}: {a})|]
  where side = "side" :: String

main :: IO ()
main = do
  putStrLn (greet "Ada" 7)
  mapM_ (putStrLn . describe) [Circle 1, Square 2.5]
  let xs = [1, 2, 3] :: [Int]
  putStrLn [fmt|{length xs} items, sum {sum xs:>6}|]
  putStrLn [fmtTrim|
    several
      lines {show xs}
    end
    |]
