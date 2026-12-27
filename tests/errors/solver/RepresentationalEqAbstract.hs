{-# LANGUAGE RoleAnnotations #-}

module RepresentationalEqAbstract where

import Data.Coerce

newtype Age = Age Int

type role T nominal
data T a = T a

f :: T Int -> T Age
f = coerce
