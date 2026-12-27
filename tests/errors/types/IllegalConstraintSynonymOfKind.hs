{-# LANGUAGE Haskell2010, KindSignatures #-}

module IllegalConstraintSynonymOfKind where

type C a = Eq a
