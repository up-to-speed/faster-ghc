module DerivErrLastArgMustBeApp where

import Data.Data

deriving instance (Data a, Data b) => Data (a -> b)
