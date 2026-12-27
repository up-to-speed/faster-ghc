-- flags: -Wderiving-typeable
module UselessTypeable where

import Data.Typeable

data T = A | B
  deriving Typeable
