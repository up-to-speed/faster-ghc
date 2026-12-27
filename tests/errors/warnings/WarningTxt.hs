-- needs: Warned.hs
module WarningTxt where

import Warned

f, g :: Int
f = risky
g = partial

data U = U T
