module HolesTyped where

import Data.Char (toUpper)

shout :: String -> String
shout s = map _ s

compose :: (a -> b) -> (b -> c) -> a -> c
compose f g x = _result

folded :: [Int] -> Int
folded = foldr _step 0

named :: _ -> Int
named x = x + 1

partial :: Maybe _a -> [_]
partial (Just x) = [x]
partial Nothing = []

inDo :: IO ()
inDo = do
  x <- getLine
  _ x
