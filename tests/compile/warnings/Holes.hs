{-# LANGUAGE NamedWildCards #-}
{-# LANGUAGE PartialTypeSignatures #-}
{-# LANGUAGE ScopedTypeVariables #-}
-- Holes in type signatures, and the local variables that GHC tells about them
module Holes where

import Data.Maybe (fromMaybe)

both :: _ => a -> a -> (Bool, _)
both x y = (x == y, show x)

named :: _first -> Maybe _first -> Int -> _rest
named x my n = replicate n (fromMaybe x my)

inner :: forall a b. (Show a, Ord b) => [a] -> [b] -> (String, Bool)
inner as bs = (concatMap line as, ordered bs)
  where
    line :: a -> _
    line a = show a ++ "\n"
    ordered :: _ => _ -> Bool
    ordered (x : y : rest) = x <= y && ordered (y : rest)
    ordered _ = True

pattern' :: [c] -> Int
pattern' = \(xs :: _) -> let (n :: _, ys) = (length xs, reverse xs) in n + length (ys :: [_])

applied :: Functor f => f Int -> f _
applied = fmap (\n -> let m = n + 1; k = m * 2; j = k - n; i = j; h = i; g = h; f = g in (f :: _) + m)
