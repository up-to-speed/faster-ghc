{-# LANGUAGE LambdaCase #-}

module LambdaCasesInFunAppExpr where

f = zipWith \cases { _ _ -> 1 }
