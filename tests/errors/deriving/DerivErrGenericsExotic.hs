{-# LANGUAGE MagicHash #-}

module DerivErrGenericsExotic where

import GHC.Exts
import GHC.Generics

data T = MkT (Array# Int)
  deriving Generic
