{-# LANGUAGE TypeFamilies #-}

module TyFamNameMismatch where

type family F a where
  Maybe Int = Bool
