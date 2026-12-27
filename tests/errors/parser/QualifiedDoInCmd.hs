{-# LANGUAGE Arrows, QualifiedDo #-}

module QualifiedDoInCmd where

import qualified Prelude as P
import Control.Arrow

f :: Arrow a => a Int Int
f = proc x -> P.do
  returnA -< x
