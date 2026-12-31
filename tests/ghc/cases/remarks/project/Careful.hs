{-# LANGUAGE Safe #-}
module Careful where

import Data.Char (toUpper)
import qualified Data.Sequence as Seq
import Data.Maybe

line :: [Int] -> Seq.Seq Int
line = Seq.fromList
