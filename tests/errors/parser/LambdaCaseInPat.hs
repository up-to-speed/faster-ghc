{-# LANGUAGE LambdaCase #-}

module LambdaCaseInPat where

f (\case _ -> 1) = 1
