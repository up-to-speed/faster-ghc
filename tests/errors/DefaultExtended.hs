{-# LANGUAGE ExtendedDefaultRules #-}
module DefaultExtended where

data T = T

default (T, Int -> Int, [])
