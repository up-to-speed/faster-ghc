{-# LANGUAGE TemplateHaskell #-}

module BadlyStaged where

f = [| \x -> $x |]
