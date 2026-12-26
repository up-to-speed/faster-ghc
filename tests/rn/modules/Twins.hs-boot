module Twins where

data Box a = Box (Maybe a)
data Pair f a = Pair { one :: f a, two :: Box a }

instance Eq a => Eq (Box a)
instance Show (Box a)

make :: a -> Box a
