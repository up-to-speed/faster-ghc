{-# LANGUAGE TypeFamilies #-}
module ParseFamilyNameless where

type family (a :: Bool) :: Bool where
  F True = False
