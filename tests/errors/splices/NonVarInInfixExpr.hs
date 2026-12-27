{-# LANGUAGE TemplateHaskell #-}

module NonVarInInfixExpr where

import Language.Haskell.TH

f = $(uInfixE [|1|] [|id id|] [|2|])
