module Corners (corners) where

corners :: String -> Maybe Int
corners name = lookup name [("triangle", 3), ("square", 4)]
