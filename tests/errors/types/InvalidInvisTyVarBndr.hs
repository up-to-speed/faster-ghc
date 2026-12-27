{-# LANGUAGE TypeAbstractions #-}

module InvalidInvisTyVarBndr where

import Data.Kind

type T :: Type -> Type
data T @a = MkT
