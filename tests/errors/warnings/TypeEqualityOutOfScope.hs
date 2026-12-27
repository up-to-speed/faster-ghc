-- flags: -Wcompat
module TypeEqualityOutOfScope where

import Prelude (id)

f :: (a ~ b) => a -> b
f = id
