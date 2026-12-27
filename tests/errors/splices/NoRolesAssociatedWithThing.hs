{-# LANGUAGE TemplateHaskell #-}

module NoRolesAssociatedWithThing where

import Language.Haskell.TH

f = $(reifyRoles 'id >> [| 1 |])
