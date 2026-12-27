{-# LANGUAGE TemplateHaskell #-}
-- | `reify` of a type of the same group of declarations.
module SpliceReifyType where

import Language.Haskell.TH

data T = A | B

names :: String
names = $(reify ''T >>= stringE . show)
