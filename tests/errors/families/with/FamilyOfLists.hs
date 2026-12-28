{-# LANGUAGE TypeFamilies #-}
module FamilyOfLists where

import FamilyOpen

type instance Element [a] = a
