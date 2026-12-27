module Leaf where

import Point
import {-# SOURCE #-} Tree

data Leaf = Leaf | Small Tree

weight :: Leaf -> Int
weight Leaf = unit
weight (Small t) = size t
