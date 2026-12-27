{-# LANGUAGE TypeFamilies #-}

module FamInstLHSUnusedForall where

type family F a
type instance forall a b. F [a] = Int
