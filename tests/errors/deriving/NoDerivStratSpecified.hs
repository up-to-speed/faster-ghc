-- flags: -Wmissing-deriving-strategies
module NoDerivStratSpecified where

newtype Age = Age Int
  deriving (Eq, Show)

deriving instance Ord Age
