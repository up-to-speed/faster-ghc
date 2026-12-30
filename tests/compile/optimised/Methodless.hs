{-# OPTIONS_GHC -O #-}
-- | An instance without code for its only method: GHC reads the type of the method last, after it has found the instances for the derived code.
module Methodless where

import Unopened

data F a = F a | L deriving (Eq, Ord, Show)

instance Static F
