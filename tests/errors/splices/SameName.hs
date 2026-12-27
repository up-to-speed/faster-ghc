{-# LANGUAGE TemplateHaskell #-}

module SameName where

import Language.Haskell.TH

$(newName "T" >>= \t -> pure [DataD [] t [] Nothing [NormalC t []] []])
