module DerivErrCannotEtaReduceEnough where

newtype T a = T (a -> a)
  deriving Applicative
