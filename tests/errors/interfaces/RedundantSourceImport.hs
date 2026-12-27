-- needs: Both.hs-boot Both.hs
module RedundantSourceImport where

import Both
import {-# SOURCE #-} Both (T)

f :: T
f = both
