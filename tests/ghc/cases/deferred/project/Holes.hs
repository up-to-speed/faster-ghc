{-# OPTIONS_GHC -fdefer-typed-holes #-}
module Main (main) where

import Control.Exception (TypeError (..), handle)

half :: Int -> Int
half n = n `_by` 2

rest :: (Show a, Num a) => a -> String
rest x = show (_ + x)

main :: IO ()
main = do
  putStrLn "before"
  mapM_ (handle (\(TypeError e) -> putStrLn e) . putStrLn) [show (half 3), rest (1 :: Double)]
  _last "after"
