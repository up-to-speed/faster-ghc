{-# LANGUAGE TemplateHaskell #-}

module IllegalStaticExpression where

import Language.Haskell.TH

f = $(staticE [| 1 |])
