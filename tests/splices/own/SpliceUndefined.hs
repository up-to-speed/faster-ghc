{-# LANGUAGE TemplateHaskell #-}
module SpliceUndefined where

import Language.Haskell.TH

answer :: Int -> Int
answer n = $(lamE [varP (mkName "m")] undefined) n
