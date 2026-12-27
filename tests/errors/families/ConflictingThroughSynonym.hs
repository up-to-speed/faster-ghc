{-# LANGUAGE TypeFamilies #-}

module ConflictingThroughSynonym where

type family F a

type S = Int

type instance F S = Bool
type instance F Int = Char
