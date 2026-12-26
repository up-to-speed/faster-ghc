{-# LANGUAGE BangPatterns, BinaryLiterals, Haskell2010, LambdaCase, MagicHash, MultiWayIf, NegativeLiterals, NumDecimals, OverloadedStrings #-}
{-# LANGUAGE Arrows, ParallelListComp, TransformListComp, MonadComprehensions, RecursiveDo, ViewPatterns, PatternSynonyms, TypeApplications #-}
{-# OPTIONS_GHC -Wredundant-bang-patterns -Wunbanged-strict-patterns -Wwrong-do-bind -Widentities -Wincomplete-record-updates #-}
-- What the desugarer warns about.
module Desugar where

import Control.Arrow
import Data.Int (Int8)
import Data.String (IsString (..))
import Data.Word (Word16, Word8)
import GHC.Exts (Int (..), Int#, Word#)
import Numeric.Natural (Natural)

data Shape = Circle { radius :: Int, colour :: Colour } | Square { side :: Int } | Int :+: Int | Shape `Then` [Shape]

data Colour = Red | Green | Blue | Other Double

infixr 5 :+:

newtype Name = Name String deriving (Eq)

instance IsString Name where
  fromString = Name

-- Patterns.

corners :: Shape -> Int
corners Circle {} = 0
corners (Square 0) = 1

nested :: Maybe (Either Colour (Int, [Bool])) -> Int
nested Nothing = 0
nested (Just (Left Red)) = 1
nested (Just (Right (2, [True]))) = 2

several :: Colour -> Bool -> [Int] -> Int
several Red True [] = 1
several Green False [_, _] = 2

numbers :: Int -> Double -> Char -> String -> Name -> Int
numbers 1 2.5 'c' "text" "name" = 1
numbers (-1) (-2.5e-3) '\n' ('a' : _) "other" = 2

twice :: Colour -> Int
twice Red = 1
twice Red = 2
twice _ = 3

guarded :: Int -> Int
guarded x | x > 1 = 1 | x < 0 = 2

never :: Bool -> Bool -> Int
never True !x | x = 1 | False = 2 | otherwise = 3 | x = 4
never !_ True = 5
never _ _ = 6

bang :: Int -> Int
bang !x = case x of { !y | y > 0 -> 1; !y -> y }

cases :: Shape -> Colour -> Int
cases s = \case { Red -> 1; Blue | Circle {} <- s -> 2 }

lambda :: Maybe a -> a
lambda = \(Just x) -> x

binding :: [Int] -> Int
binding l = let (x : _) = l; [y] = l in x + y

ways :: Int -> Int
ways x = if | x > 1 -> 1 | x == 2, True <- x > 3 -> 2

list :: [Maybe Int] -> [Int]
list l = [x | Just x <- l] ++ [x + y | x <- [1 ..] | y <- [2, 1]] ++ [x | x <- [3 .. 1], then reverse]

update :: Shape -> Shape
update s = s { radius = 2 }

-- Statements.

actions :: IO Int
actions = do
  return 1
  mapM print [1 :: Int, 2]
  return (print 'c')
  Just x <- return (Just 1)
  _ <- return ()
  let !y = x + 1
  return y

discarded :: IO ()
discarded = return 'c' >> do { return True; print 'x' } >> mdo { rec { a <- return b; b <- return 1; return a }; print a }

unboxed :: Int -> Int
unboxed n = let (I# m) = n; !(I# k) = n in I# k + I# m

-- Numbers.

literals :: (Int8, Word8, Word16, Natural, Int)
literals = (128, 256, -1, -2, 0x1ffffffffffffffff)

limits :: ([Int8], [Word8])
limits = ([-128, -129, 1e3], [0b111111111])

empties :: ([Int], [Int], String, [Word8])
empties = ([5 .. 1], [1, 2 .. 0], ['z' .. 'a'], [255, 254 .. 255])

same :: Int -> Integer -> (Int, Integer, Double, Int)
same a b = (fromIntegral a, toInteger b, realToFrac (1 :: Double), fromInteger (toInteger a))

-- Pragmas.

{-# NOINLINE stay #-}
stay :: Num a => a -> a
stay x = x
{-# SPECIALISE stay :: Int -> Int #-}

{-# SPECIALISE foreign' :: Int -> Int #-}
foreign' :: Num a => a -> a
foreign' = negate

inlined, rewritten, waiting :: Int -> Int
inlined x = x + 1
rewritten x = x
{-# INLINE [1] waiting #-}
waiting x = x

{-# RULES
"inlined/2" forall x. inlined (inlined x) = x
"rewritten/waiting" forall x. rewritten (waiting x) = waiting x
"waiting" [2] forall x. waiting x = x
"constructor" forall x. Just (stay x) = Just x
"identity" forall x. rewritten (fromIntegral (x :: Int)) = x
  #-}

-- Arrows.

arrow :: ArrowChoice a => a Shape Int
arrow = proc s -> case s of { Circle { radius = r } -> returnA -< r; Square 1 -> returnA -< 1 }

pattern Unit :: ()
pattern Unit = ()

synonym :: () -> Int
synonym Unit = 1

view :: Int -> Int
view (even -> True) = 1
view (subtract 1 -> 2) = 2
