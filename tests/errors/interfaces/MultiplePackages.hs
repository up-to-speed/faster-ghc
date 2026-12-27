-- flags: -package "base (Prelude, Data.List as X)" -package "containers (Data.Map as X)"
module MultiplePackages where

import X

f :: Int
f = 1
