-- | A newtype over a type that nobody has read, and a constant whose interface says nothing about its closure
module Wrap1 where

import Held1

newtype N1 = N1 D1

n1 :: N1
n1 = N1 E1
