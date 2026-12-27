module WrongMethodName where

import qualified Data.Map as M

data T = T

instance Eq T where
  neq = undefined

instance Ord T where
  compare _ _ = EQ
  lookup = M.lookup

instance Show T where
  shows T = "T"
  sho T = "T"
