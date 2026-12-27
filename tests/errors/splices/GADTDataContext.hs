{-# LANGUAGE TemplateHaskell, DatatypeContexts #-}

module GADTDataContext where

import Language.Haskell.TH

$(pure <$> dataD (cxt [conT ''Eq `appT` conT ''Int]) (mkName "T") [] Nothing
    [gadtC [mkName "A"] [] (conT (mkName "T"))] [])
