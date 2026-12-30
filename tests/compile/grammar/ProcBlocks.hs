{-# LANGUAGE Arrows, BlockArguments, LambdaCase, MultiWayIf #-}
-- Arrow commands whose left side ends with a block, and commands that hold the arrow in their blocks
module ProcBlocks where

import Control.Arrow

data T = A | B | C deriving (Eq, Show)

afterCase :: T -> Int -> Int
afterCase t = proc x -> do
  y
    <- case t of
         A -> (+ 1)
         B -> \n -> case n of
           0 -> 1
           _ -> 2
         C -> id
    -< x
  returnA -< y

braces :: T -> Int -> Int
braces t = proc x -> case t of { A -> (+ 1); _ -> id } -< x

inside :: Int -> Int
inside = proc x -> case x of
  0 -> returnA -< 1
  _ -> do
    y <- (+ 1) -< x
    returnA -< y

afterDo :: Int -> Int
afterDo = proc x -> do
  y <- do
         z <- (+ 1)
         pure (z * 2)
    -< x
  returnA -< y

afterLambdaCase :: T -> Int
afterLambdaCase = proc t -> do
  y <- \case
         A -> 1
         B -> 2
         C -> 3
    -< t
  z <- (\cases
         A -> 1
         _ -> 3)
    -< t
  returnA -< y + z

afterMultiWay :: Bool -> Int -> Int
afterMultiWay b = proc x -> do
  y <- if | b -> (+ 1)
          | otherwise -> id
    -< x
  returnA -< y

argument :: Int -> Int
argument = proc x -> do
  y <- flip const () \case
         0 -> 1
         n -> n
    -< x
  returnA -< y

higher :: (Int -> Int) -> Int -> Int
higher f = proc x -> do
  y <- case x of
         0 -> f
         _ -> id
    -<< x
  returnA -< y
