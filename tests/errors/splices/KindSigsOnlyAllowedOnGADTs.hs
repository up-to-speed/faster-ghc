{-# LANGUAGE TemplateHaskell #-}

module KindSigsOnlyAllowedOnGADTs where

import Language.Haskell.TH

$(pure <$> dataD (cxt []) (mkName "T") [] (Just StarT) [normalC (mkName "MkT") []] [])
