{-# LANGUAGE GADTs, StrictData #-}
-- | Whether a field of the constructor can be unpacked depends on the fields of `Message`, and those on instances of a family that this module has read none of. GHC then doesn't look at
-- the family's argument, which is a family itself.
module Effects (Effect (..), describe) where

import Flake
import Message

data Effect a where
    Send :: Message -> Effect ()
    Find :: Flake Bool -> Effect (Maybe Message)

describe :: Effect a -> [Int] -> String
describe (Send m) ns = concatMap (\n -> show (n + number m)) ns
describe (Find (Flake n)) ns = concat [show k | k <- ns, k > n]
