{-# LANGUAGE TemplateHaskell #-}

module MismatchedSpliceTypeTyped where

f x = [| $$x |]
