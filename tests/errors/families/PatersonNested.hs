{-# LANGUAGE TypeFamilies #-}

module PatersonNested where

type family F a

type instance F [a] = F (F a)
