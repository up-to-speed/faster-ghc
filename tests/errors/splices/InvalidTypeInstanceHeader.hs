{-# LANGUAGE TemplateHaskell, TypeFamilies #-}

module InvalidTypeInstanceHeader where

import Language.Haskell.TH

$(pure [DataInstD [] Nothing (VarT (mkName "a")) Nothing [] []])
