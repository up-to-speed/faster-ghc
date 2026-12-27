{-# LANGUAGE TypeFamilies #-}

module FamInstLHSUnusedBoundTyVars where

type T v = Int

type family F a
type instance F (T a) = a
