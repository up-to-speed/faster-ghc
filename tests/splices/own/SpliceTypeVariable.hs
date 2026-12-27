{-# LANGUAGE TemplateHaskell #-}
-- | A type variable with a name in capitals.
module SpliceTypeVariable where

import Language.Haskell.TH

size :: Maybe $(varT (mkName "A")) -> Int
size _ = 0
