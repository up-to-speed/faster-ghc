{-# LANGUAGE Arrows, RebindableSyntax, RankNTypes #-}

module ReboundIfPolymorphic where

import Prelude
import Control.Arrow

ifThenElse :: r -> r -> r -> r
ifThenElse _ x _ = x

f :: Arrow a => a Int Int
f = proc x -> if x then returnA -< x else returnA -< x
