{-# LANGUAGE TypeFamilies, DataKinds #-}

module OversaturatedVisibleKindArg where

import Data.Kind

type family F :: forall (a :: Type). Type where
  F @a = Maybe a
