-- | The dictionaries for `Fix Maybe` and `Maybe (Fix Maybe)` need each other. GHC would open the interface of the module with the superclass of `Kind` only if it had to know the arity
-- of one of these dictionaries.
module Loop where

import Fix
import Kind

loop :: Num a => a -> Fix Maybe -> [a]
loop a x = map more (kinds x) where more m = a + fromIntegral (m + kind x)
