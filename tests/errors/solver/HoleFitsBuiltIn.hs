-- flags: -fno-max-valid-hole-fits -funclutter-valid-hole-fits
-- Constructors with a syntax of their own are tried without an import, and GHC counts that of `Solo` among them.
module HoleFitsBuiltIn where

import Prelude (Int, const)

anything :: Int -> Int
anything n = const n _

list :: [Int]
list = _

unit :: ()
unit = _
