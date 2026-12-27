{-# LANGUAGE GADTs #-}

module SkolemEscape where

import Data.Kind

data F :: forall (c1 :: k). k -> Type where
  MkF :: F (a :: u)
