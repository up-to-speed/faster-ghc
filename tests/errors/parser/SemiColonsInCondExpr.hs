{-# LANGUAGE NoDoAndIfThenElse #-}

module SemiColonsInCondExpr where

f x = do
  if x; then 1; else 2
