{-# LANGUAGE TypeFamilies #-}

module TyFamResultDisabled where

type family F a = r where
  F a = a
