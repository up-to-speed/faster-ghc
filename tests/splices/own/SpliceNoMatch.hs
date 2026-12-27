{-# LANGUAGE TemplateHaskell #-}
-- | A case without an alternative for the value, in the code of the splice.
module SpliceNoMatch where

import Language.Haskell.TH

text :: String
text = $(case "abc" of { 'x' : rest -> litE (stringL rest) })
