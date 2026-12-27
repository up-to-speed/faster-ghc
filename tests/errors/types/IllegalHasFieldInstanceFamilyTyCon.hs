{-# LANGUAGE DataKinds, TypeFamilies #-}

module IllegalHasFieldInstanceFamilyTyCon where

import GHC.Records

data family T a

instance HasField "size" (T a) Int where
  getField _ = 1
