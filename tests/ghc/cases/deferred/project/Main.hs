-- Every kind of error that can wait. The program runs, and says what is wrong when it gets there.
module Main (main) where

import Control.Exception (SomeException, evaluate, try)
import Data.Coerce (coerce)
import qualified Data.List as List

newtype Age = Age Int
data Colour = Red | Green
data Any = forall a. Any a

wrong :: Bool
wrong = 'a'

missing :: Colour -> String
missing c = show c

unknown :: Int -> Int
unknown n = n + nowhere n

elsewhere :: [Int] -> [Int]
elsewhere = List.nowhere

ambiguous :: String
ambiguous = show (read "1")

given :: Ord a => a -> a -> String
given x y = if x < y then show x else "no"

local :: Int -> Int
local n =
  let f :: Char -> Int
      f c = c + n
  in f 'x' + length n

coerced :: Age -> Bool
coerced = coerce

pair :: (Int, Bool)
pair = (True, 3 :: Int)

escaped :: Any -> Int
escaped (Any x) = x

itself x = x x

polymorphic :: (forall a. a -> a) -> Int
polymorphic i = i 3

rigid :: Int
rigid = polymorphic (\y -> y + 1)

class Shape a where { area :: a -> Int; name :: a }
instance Shape Colour where { area c = c; name = "colour" }

tell :: String -> a -> IO ()
tell what x = do
  r <- try (evaluate x)
  case r of
    Left e -> putStrLn (what ++ ": " ++ show (e :: SomeException))
    Right _ -> putStrLn (what ++ " is fine")

main :: IO ()
main = do
  tell "wrong" wrong
  tell "missing" (length (missing Red))
  tell "unknown" (unknown 2)
  tell "elsewhere" (elsewhere [1])
  tell "ambiguous" (length ambiguous)
  tell "given" (length (given 'a' 'b'))
  tell "given, elsewhere" (given 'b' 'a')
  tell "local" (local 3)
  tell "coerced" (coerced (Age 1))
  tell "pair" pair
  tell "its first" (fst pair)
  tell "its second" (snd pair)
  tell "escaped" (escaped (Any 'x'))
  tell "itself" (itself ())
  tell "rigid" rigid
  tell "area" (area Green)
  tell "name" (name :: Colour)
