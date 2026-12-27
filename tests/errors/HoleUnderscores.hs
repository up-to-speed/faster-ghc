module HoleUnderscores where

import Data.Char

f :: Char -> Maybe Int
f c
  | isDigit c = Just (_ c)
  | otherwise = __
