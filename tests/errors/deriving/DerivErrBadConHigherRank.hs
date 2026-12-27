module DerivErrBadConHigherRank where

data T = MkT (forall a. a -> a)
  deriving Eq
