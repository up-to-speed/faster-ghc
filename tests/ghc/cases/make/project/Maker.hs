module Maker where

import Language.Haskell.TH
import Point

made :: Int -> Q Exp
made n = litE (integerL (fromIntegral (n + unit)))
