{-# LANGUAGE ForeignFunctionInterface, TemplateHaskell #-}
module Calls (sums, others, how) where

import Data.Int (Int32)
import Quotes

pieces "pieces_of_calls"

foreign import ccall unsafe "pieces_of_calls" how :: IO Int32

-- | Two pieces in one group of declarations, a third behind a splice
sums :: Int32 -> [Int32]
sums x = [$(c "TWICE(x) + 1") x, $(c "x * MORE") x]

return []

others :: Int32 -> Integer
others x = fromIntegral ($(cxx "TWICE(x) - MORE") x) + $(counted 3) + $(counted 4)
