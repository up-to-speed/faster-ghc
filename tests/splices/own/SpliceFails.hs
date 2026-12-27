{-# LANGUAGE TemplateHaskell #-}
-- | `fail` in Q: the text alone, with the contexts of the splice.
module SpliceFails where

import Language.Haskell.TH

answer :: Int
answer = $(do
    name <- newName "x"
    _ <- fail ("nothing to say about " ++ nameBase name)
    varE name)
