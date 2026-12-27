{-# LANGUAGE UnliftedDatatypes #-}

module ForAllEscapeError where

import GHC.Exts

type T :: TYPE (BoxedRep l)
data T = MkT
