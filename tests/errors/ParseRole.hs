{-# LANGUAGE RoleAnnotations #-}
module ParseRole where

data T a b = T a b
type role T nominal repesentational
