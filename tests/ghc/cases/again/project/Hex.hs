module Hex where

import Numeric (showHex)

hex :: Int -> String
hex n = showHex n ""
