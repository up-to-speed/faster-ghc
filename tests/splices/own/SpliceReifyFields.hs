{-# LANGUAGE TemplateHaskell #-}
-- | GHC gives a constructor new type variables before it reads the types of its fields. A `forall` in one of them takes the next number.
module SpliceReifyFields where

import Language.Haskell.TH
import Text.ParserCombinators.ReadP (ReadP)

$(do parser <- reify ''ReadP
     monad <- reify ''Q
     reportWarning (show parser)
     reportWarning (show monad)
     pure [])
