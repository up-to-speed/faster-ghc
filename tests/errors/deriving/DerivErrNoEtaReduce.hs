{-# LANGUAGE DerivingVia #-}

module DerivErrNoEtaReduce where

newtype Wrap a b = Wrap a

newtype T a = T (Maybe a)
  deriving Functor via (Wrap a)
