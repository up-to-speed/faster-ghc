{-# LANGUAGE TemplateHaskell #-}
module Wrong where

import Language.Haskell.TH.Syntax (addTempFile, lift, runIO)

other :: Bool
other = 'c'

made :: Int
made = $(do
  f <- addTempFile "txt"
  runIO (writeFile f "x" >> appendFile "names" (f ++ "\n"))
  lift (1 :: Int))
