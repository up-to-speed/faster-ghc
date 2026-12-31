{-# OPTIONS_GHC -O #-}
{-# LANGUAGE RankNTypes #-}
-- | A call that the specialiser never needs: whether its dictionaries are worth it isn't decided then, which would read the superclasses.
module Chosen (preview) where

import Choosing (Choice)
import Data.Functor.Const (Const (..))
import Data.Monoid (First (..))

preview :: (forall p f. (Choice p, Applicative f) => p a (f a) -> p s (f s)) -> s -> Maybe a
preview lens = getFirst . getConst . lens (Const . First . Just)
