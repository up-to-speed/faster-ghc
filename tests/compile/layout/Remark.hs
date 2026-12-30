-- | The same where a comment without a newline ends in the column of the alternatives.
module Remark (choice) where

choice :: Maybe Int -> Int
choice x = case x of
  Just 1 -> 2
  Just 3 -> 4
--