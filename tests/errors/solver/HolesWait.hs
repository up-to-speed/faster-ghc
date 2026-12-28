-- flags: -fdefer-typed-holes -Wall
module HolesWait where

import Data.Maybe (fromMaybe)

pick :: Maybe Int -> Int
pick m = fromMaybe _ m

name :: String -> String
name s = _name s ++ show wrong
  where wrong = _

still :: Int
still = undefined + _x + length 'a'
