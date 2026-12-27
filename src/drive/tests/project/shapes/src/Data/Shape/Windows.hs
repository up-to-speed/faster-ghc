-- | Only for Windows: other systems lack what it imports, and there it would be in a circle with "Data.Shape".
module Data.Shape.Windows (limit) where

import Data.Shape (area)
import System.Win32.Types (nullHANDLE)

limit :: Int
limit = if nullHANDLE == nullHANDLE then round (area undefined) else 0
