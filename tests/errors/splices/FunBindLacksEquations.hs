{-# LANGUAGE TemplateHaskell #-}

module FunBindLacksEquations where

import Language.Haskell.TH

$(pure <$> funD (mkName "f") [])
