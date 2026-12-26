module Ropes.Strand (Strand (..), strands) where

import Ropes (ropeLength)

data Strand = Thin | Thick
  deriving (Eq, Ord, Show, Read, Enum, Bounded)

strands :: [(Strand, Int)]
strands = [(s, ropeLength + fromEnum s) | s <- [minBound ..]]
