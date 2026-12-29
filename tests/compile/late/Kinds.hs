{-# LANGUAGE GADTs, DataKinds #-}
-- | Types whose variables have a synonym as their kind.
module Kinds where
import GHC.TypeNats
import Data.Proxy

data Shape = Bits Nat | Plain

data Of (s :: Shape) where
  OfBits :: Proxy n -> Of (Bits n)
  OfPlain :: Of Plain

class Shown (s :: Shape) where shown :: Proxy s -> Int
instance Shown Plain where shown _ = 1
instance Shown (Bits n) where shown _ = 2

use :: Shown s => Of s -> Int
use _ = 1
