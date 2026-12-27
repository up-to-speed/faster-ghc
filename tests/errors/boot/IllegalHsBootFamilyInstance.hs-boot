{-# LANGUAGE TypeFamilies #-}

module IllegalHsBootFamilyInstance where

type family F a

type instance F Int = Bool

data family D a

data instance D Int = MkD
