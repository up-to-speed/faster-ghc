{-# LANGUAGE TypeFamilies #-}

module InaccessibleCoAxBranch where

type family F a where
  F a = Int
  F Bool = Char
