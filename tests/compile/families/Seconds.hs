{-# LANGUAGE DataKinds, TypeOperators #-}
-- | A synonym with a cast in it: `1 / 1` has the kind `Quotient Nat Nat`.
module Seconds where

import Ratios

type Second = 1 / 1
