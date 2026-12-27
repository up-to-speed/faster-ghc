{-# LANGUAGE TemplateHaskell #-}
-- Declaration splices that don't stand at the top level: the parser's errors
module SpliceInLet where

import Language.Haskell.TH

local :: Int
local = let $(pure []) in 3

below :: Int
below = one
  where
    $(sequence [valD (varP (mkName "one")) (normalB (litE (integerL 1))) []])
    two = 2 :: Int

class Shape a where
  area :: a -> Int
  $(pure [])

instance Shape Int where
  area = id
  $(pure [])
