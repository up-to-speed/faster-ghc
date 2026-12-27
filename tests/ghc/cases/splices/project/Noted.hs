-- | Annotations: GHC runs them, too.
module Noted where

import Inner

{-# ANN module "HLint: ignore" #-}

{-# ANN counted (Just (2 :: Int)) #-}
{-# ANN counted "a second one" #-}
counted :: Int
counted = width

{-# ANN type Kind greeting #-}
data Kind = Kind
