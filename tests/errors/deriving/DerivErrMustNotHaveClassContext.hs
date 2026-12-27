{-# LANGUAGE DatatypeContexts #-}

module DerivErrMustNotHaveClassContext where

data Show a => T a = MkT a
  deriving Functor
