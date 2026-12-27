{-# LANGUAGE DataKinds #-}

module IllegalHasFieldInstanceNotATyCon where

import GHC.Records

instance HasField "size" a Int where
  getField _ = 1
