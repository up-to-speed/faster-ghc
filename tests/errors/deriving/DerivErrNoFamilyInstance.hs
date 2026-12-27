{-# LANGUAGE TypeFamilies #-}

module DerivErrNoFamilyInstance where

data family F a

deriving instance Show (F Int)
