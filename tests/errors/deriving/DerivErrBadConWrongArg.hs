module DerivErrBadConWrongArg where

data T a = MkT (Either a Int)
  deriving Functor
