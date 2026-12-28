{-# LANGUAGE LinearTypes, GADTs, DataKinds, DeriveGeneric, StandaloneDeriving #-}
-- The product of two multiplicities is a built-in type family without rules.
module Multiplied where

import GHC.Exts (Multiplicity (..))
import GHC.Generics (Generic)

data Held (m :: Multiplicity) a where Held :: a %m -> Held m a

deriving instance Generic (Held m a)

held :: Held m a %n -> a
held (Held x) = x

deeper :: Held m (Held n a) %k -> a
deeper (Held (Held x)) = x

-- Without signatures, so the solver looks at what the types of the instance above have left
there = [back]
back = take 1 (concat there)
