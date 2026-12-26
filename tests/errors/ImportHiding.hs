-- flags: -Wall
-- | `hiding` something that isn't there is a warning, but for a qualified name.
module ImportHiding where

import Data.List hiding (sortt, Foo (..), foldl')
import Data.Maybe hiding (Maybe (Justt), Just)
import Data.Char (isUpperr)

h :: Int
h = 1
