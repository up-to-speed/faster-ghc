module Derived where
data T = L | N T Int T deriving (Eq, Show)
