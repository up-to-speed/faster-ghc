{-# LANGUAGE TemplateHaskell, ImplicitParams #-}

module InvalidImplicitParamBinding where

import Language.Haskell.TH

$(pure <$> implicitParamBindD "x" [| 1 |])
