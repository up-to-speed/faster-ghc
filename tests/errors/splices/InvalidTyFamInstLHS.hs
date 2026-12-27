{-# LANGUAGE TemplateHaskell, TypeFamilies #-}

module InvalidTyFamInstLHS where

import Language.Haskell.TH

$(pure <$> tySynInstD (tySynEqn Nothing (varT (mkName "a")) (conT ''Int)))
