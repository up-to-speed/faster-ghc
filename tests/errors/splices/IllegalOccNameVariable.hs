{-# LANGUAGE TemplateHaskell #-}

module IllegalOccNameVariable where

import Language.Haskell.TH

$(pure <$> funD (mkName "Upper") [clause [] (normalB [| 1 |]) []])
