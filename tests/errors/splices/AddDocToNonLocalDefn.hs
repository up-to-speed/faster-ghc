{-# LANGUAGE TemplateHaskell #-}

module AddDocToNonLocalDefn where

import Language.Haskell.TH

$(putDoc (DeclDoc 'map) "Applies a function." >> pure [])
