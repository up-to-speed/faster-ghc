{-# LANGUAGE DerivingVia #-}

module DerivErrDerivingViaWrongKind where

class C a

data T = T
  deriving C via Maybe
