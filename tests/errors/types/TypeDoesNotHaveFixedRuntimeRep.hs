{-# LANGUAGE PolyKinds #-}

module TypeDoesNotHaveFixedRuntimeRep where

import GHC.Exts

data T (a :: TYPE r) = MkT a
