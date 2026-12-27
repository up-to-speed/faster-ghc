{-# LANGUAGE TemplateHaskell #-}

module MismatchedSpliceTypeUntyped where

f x = [|| $x ||]
