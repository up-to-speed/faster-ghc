{-# LANGUAGE TypeFamilies #-}
module Curve where

import Point

class Curve c where type Point c

data Round

instance Curve Round where type Point Round = Pair
