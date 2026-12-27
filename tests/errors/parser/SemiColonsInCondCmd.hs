{-# LANGUAGE Arrows, NoDoAndIfThenElse #-}

module SemiColonsInCondCmd where

import Control.Arrow

f :: Bool -> ()
f = proc x -> if x; then returnA -< (); else returnA -< ()
