-- flags: -Worphans
-- needs: OpenFamily.hs
{-# LANGUAGE TypeFamilies #-}

module OrphanFamilyInstance where

import OpenFamily

type instance Element [a] = a
