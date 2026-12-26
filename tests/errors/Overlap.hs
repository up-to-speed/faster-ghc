{-# LANGUAGE FlexibleInstances, FlexibleContexts #-}
module Overlap where

class Pretty a where
  pretty :: a -> String

instance Pretty a => Pretty [a] where
  pretty = concatMap pretty

instance Pretty [Char] where
  pretty = id

instance Pretty Int where
  pretty = show

string :: String
string = pretty "abc"

general :: Pretty a => [a] -> String
general xs = pretty xs

nested :: String
nested = pretty [[1 :: Int, 2]]
