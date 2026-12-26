{-# LANGUAGE TemplateHaskell #-}
module Main (main) where

import Language.Haskell.TH (runIO, stringE)
import System.Exit
import System.Process

-- | This package's file, though the package `shapes` has one of the same name.
names :: String
names = $(runIO (readFile "data/names.txt") >>= stringE)

main :: IO ()
main = do
  (code, out, _) <- readProcessWithExitCode "shapely" ["hello"] ""
  putStrLn out
  if code == ExitSuccess && "hello" `elem` lines out && names == "app\n" then exitSuccess else exitFailure
