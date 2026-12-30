{-# LANGUAGE TemplateHaskell #-}
module Fails where

import Language.Haskell.TH.Syntax (addTempFile, runIO)

made :: Int
made = $(do
  f <- addTempFile "txt"
  runIO (writeFile f "x" >> appendFile "names" (f ++ "\n"))
  fail "no")
