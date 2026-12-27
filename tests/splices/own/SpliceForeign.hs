{-# LANGUAGE TemplateHaskell, ForeignFunctionInterface #-}
-- | What GHC calls an "impent" is the text that names the C function.
module SpliceForeign where

import Language.Haskell.TH

return <$> forImpD cCall safe "math.h sin \"cos\"" (mkName "sine") [t| Double -> Double |]
