{-# LANGUAGE LambdaCase #-}

module LambdaCaseInFunAppExpr where

f = map \case { _ -> 1 }
