{-# LANGUAGE LambdaCase, ViewPatterns #-}
module Arity where

import Control.Monad (forM_, when)

one :: Int
one x = x

two :: Int -> Int
two x y = x + y
two x z = x - z

three :: Int -> Int -> Int
three = \x y z -> x

four :: Int
four = \case
  0 -> 1
  n -> n

five :: String -> Int
five (length "x" -> n) = n

six :: String
six = concat ["a"] ["b"]

seven :: IO ()
seven = do
  forM_ [1, 2, 3 :: Int]
  when True
  putStrLn "a" "b"
  mapM_ print [1 :: Int] [2 :: Int]

eight :: Maybe Int
eight = fmap (+ 1)

nine :: Int -> Int
nine = max 1 2

ten :: (Int -> Int) -> Int
ten f = f
