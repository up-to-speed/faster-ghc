module LayoutCase where

f :: Maybe Int -> Int
f m = case m of
  Just x -> x
    Nothing -> 0
