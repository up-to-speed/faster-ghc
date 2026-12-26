module MethodSynonym where

import Control.Monad (foldM)

type Label a = (Int, a)

-- The instance puts IO in front of a list that has a synonym inside.
class Labels m g where
  labels :: g a -> m [Label a]

instance Labels IO [] where
  labels a = let add vs l = return ((1, l) : vs) in foldM add [] a
