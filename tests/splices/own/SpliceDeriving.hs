{-# LANGUAGE TemplateHaskell #-}
-- | An instance made by a splice for a class that it doesn't fit.
module SpliceDeriving where

import Language.Haskell.TH

data T = T (Int -> Int)

$(pure [StandaloneDerivD Nothing [] (AppT (ConT ''Show) (ConT ''T))])
