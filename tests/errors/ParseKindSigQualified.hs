{-# LANGUAGE StandaloneKindSignatures #-}
-- | Of several qualified names GHC names the last one.
module ParseKindSigQualified where

import Data.Kind (Type)

type First.Item, Second.Item :: Type
