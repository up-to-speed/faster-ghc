-- needs: FamilyOpen.hs FamilyOfLists.hs
{-# LANGUAGE TypeFamilies #-}
module ConflictWithImport where

import FamilyOfLists
import FamilyOpen

type instance Element [Bool] = Char
