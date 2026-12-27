-- flags: -Wunused-type-patterns
{-# LANGUAGE TypeFamilies #-}

module UnusedTypePattern where

type family F a

type instance F (Maybe a) = Int
