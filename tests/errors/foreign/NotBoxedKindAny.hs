{-# LANGUAGE DataKinds, GHCForeignImportPrim, UnliftedFFITypes #-}

module NotBoxedKindAny where

import GHC.Exts

foreign import prim "f" f :: Any @(TYPE IntRep) -> Any
