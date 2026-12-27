-- flags: -Wredundant-strictness-flags
{-# LANGUAGE MagicHash, StrictData #-}

module LazyBangOnUnliftedType where

import GHC.Exts

data T = MkT ~(Array# Int)
