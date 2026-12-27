-- needs: Warned.hs Reexports.hs
module PragmaWarningReexported where

import Reexports

f :: Int
f = old
