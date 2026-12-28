{-# LANGUAGE CPP, TemplateHaskell #-}
-- | The interface file names what the source itself comes from (here only GHC's own `ghcversion.h`) before the files that splices asked for.
module SpliceDependsOnFile where

import Language.Haskell.TH
import Language.Haskell.TH.Syntax

text :: String
text = $(addDependentFile __FILE__ >> stringE (reverse "elif"))
