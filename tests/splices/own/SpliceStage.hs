{-# LANGUAGE TemplateHaskell #-}
-- | A splice can't run code of its own module.
module SpliceStage where

import Language.Haskell.TH

make :: Int -> Q Exp
make n = litE (integerL (toInteger n))

one :: Int
one = $(make 1)
