{-# LANGUAGE DataKinds, KindSignatures #-}
module Fields (Field (..), (:->), same) where

import GHC.TypeLits (Symbol)
import Language.Haskell.TH (Dec, Q)

newtype Field (name :: Symbol) a = Field a

type name :-> a = Field name a

same :: Q [Dec] -> Q [Dec]
same = id
