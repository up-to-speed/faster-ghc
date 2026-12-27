{-# LANGUAGE TypeFamilies #-}

module PatersonFamily where

type family F a

type instance F [a] = F (Maybe [a])
