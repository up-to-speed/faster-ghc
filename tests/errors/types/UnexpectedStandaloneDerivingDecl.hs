{-# LANGUAGE Haskell2010 #-}

module UnexpectedStandaloneDerivingDecl where

data T = A | B

deriving instance Eq T
