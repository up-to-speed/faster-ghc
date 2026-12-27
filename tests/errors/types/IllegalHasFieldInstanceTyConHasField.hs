{-# LANGUAGE DataKinds #-}

module IllegalHasFieldInstanceTyConHasField where

import GHC.Records

data T = MkT { size :: Int }

instance HasField "size" T Int where
  getField _ = 1
