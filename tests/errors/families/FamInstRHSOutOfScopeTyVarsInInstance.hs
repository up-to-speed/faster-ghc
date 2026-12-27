{-# LANGUAGE TypeFamilies #-}

module FamInstRHSOutOfScopeTyVarsInInstance where

class C a where
  data D a

instance forall a. C Int where
  data instance D Int = MkD a
