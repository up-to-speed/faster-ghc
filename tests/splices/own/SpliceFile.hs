{-# LANGUAGE TemplateHaskell #-}
-- | A file that isn't there.
module SpliceFile where

import Language.Haskell.TH

text :: String
text = $(runIO (readFile "no/such/file.txt") >>= litE . stringL)
