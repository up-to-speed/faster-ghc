module DerivErrBadConPolymorphic where

data T a = Show a => MkT a
  deriving Functor
