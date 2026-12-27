{-# LANGUAGE TemplateHaskell #-}
-- | An exception with several lines, thrown by another one's text.
module SpliceLines where

import Control.Exception
import Language.Haskell.TH

answer :: Int
answer = $(runIO (throwIO (userError "one\ntwo\n\nfour\n")))
