{-# OPTIONS_GHC -O #-}
{-# LANGUAGE PatternSynonyms, TypeFamilies #-}
module Wraps where

import Data.IntSet (IntSet)

type family Part m
type instance Part IntSet = Int

newtype Wrap m b = Wrap' m

pattern Wrap :: (b ~ Part m) => (b ~ Part m) => m -> Wrap m b
pattern Wrap {unwrap} = Wrap' unwrap
