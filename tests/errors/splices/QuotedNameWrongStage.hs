{-# LANGUAGE TemplateHaskell #-}

module QuotedNameWrongStage where

import Language.Haskell.TH

$(do let s = "inside"
     _ <- reifyType 's
     pure [])
