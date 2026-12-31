{-# OPTIONS_GHC -O #-}
{-# LANGUAGE TypeFamilies, FlexibleInstances #-}
module Uses where

import Data.Kind (Constraint, Type)
import qualified Data.IntSet as IS
import Wraps

class Filled f where
  type Dom f a :: Constraint
  type Dom f a = ()
  fill :: Dom f a => a -> f a

instance Filled (Wrap IS.IntSet) where
  type Dom (Wrap IS.IntSet) a = a ~ Part IS.IntSet
  fill = Wrap . IS.singleton
