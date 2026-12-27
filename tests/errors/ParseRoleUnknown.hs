{-# LANGUAGE RoleAnnotations #-}
module ParseRoleUnknown where

data T a b = T a b
type role T covariant contravariant
