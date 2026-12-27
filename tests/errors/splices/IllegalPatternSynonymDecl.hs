{-# LANGUAGE TemplateHaskell #-}

module IllegalPatternSynonymDecl where

import Language.Haskell.TH

$(pure <$> patSynD (mkName "P") (prefixPatSyn []) implBidir (conP 'Nothing []))
