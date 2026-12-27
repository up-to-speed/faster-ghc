module C where

import qualified Data.Map as M

import A (g, size)
import B (T (..), h)

table :: M.Map Int String
table = M.fromList [(h (T2 g), "two"), (size T1, "one")]
