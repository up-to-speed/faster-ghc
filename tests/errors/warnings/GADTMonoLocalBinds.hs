module GADTMonoLocalBinds where

import Data.Type.Equality

f :: a :~: b -> a -> b
f Refl x = x
