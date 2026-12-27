{-# LANGUAGE Arrows, GADTs #-}

module ArrowProcGADTPattern where

data D a where
  D :: D ()

get :: (D a, a) -> ()
get = proc (D, x) -> id -< x
