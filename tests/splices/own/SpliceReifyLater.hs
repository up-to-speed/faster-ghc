{-# LANGUAGE TemplateHaskell #-}
-- | `reify` of a value of the same group of declarations.
module SpliceReifyLater where

import Language.Haskell.TH

text :: String
text = $(reify 'other >>= stringE . pprint)

other :: Int
other = 1
