{-# LANGUAGE TemplateHaskell #-}
module Main (main) where

import Language.Haskell.TH.Syntax (addTempFile, lift, runIO)
import System.Directory (doesFileExist)

-- `addTempFile` only gives a name: there is no such file.
main :: IO ()
main = print $(do
  one <- addTempFile "txt"
  two <- addTempFile "txt"
  there <- runIO (mapM doesFileExist [one, two])
  lift (there, one == two))
