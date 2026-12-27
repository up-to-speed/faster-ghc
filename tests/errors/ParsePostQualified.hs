-- flags: -XHaskell2010
module ParsePostQualified where

import Data.List qualified as L
import qualified Data.Char qualified as C (ord)

f :: [Int] -> [Int]
f = L.sort
