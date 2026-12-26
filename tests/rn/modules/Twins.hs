-- | A module with its own `hs-boot` file: types with arguments are compared with their twins there, and its instances get second names.
module Twins where

import TwinsUser

data Box a = Box (Maybe a)
data Pair f a = Pair { one :: f a, two :: Box a }

instance Eq a => Eq (Box a) where
  Box x == Box y = x == y

instance Show (Box a) where
  show _ = "Box"

make :: a -> Box a
make = use
