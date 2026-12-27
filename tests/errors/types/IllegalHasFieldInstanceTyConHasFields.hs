{-# LANGUAGE DataKinds #-}

module IllegalHasFieldInstanceTyConHasFields where

import GHC.Records
import GHC.TypeLits

data T = MkT { size :: Int }

instance HasField (x :: Symbol) T Int where
  getField _ = 1
