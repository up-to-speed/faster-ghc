{-# LANGUAGE TypeFamilies #-}

module TyFamDepsDisabled where

type family F a = r | r -> a
