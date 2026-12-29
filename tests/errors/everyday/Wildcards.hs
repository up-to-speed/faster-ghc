-- flags: -Wall
{-# LANGUAGE RecordWildCards #-}
module Wildcards (Options (..), verbose', build, use) where

data Options = Options { verbose :: Bool, output :: FilePath, level :: Int }

verbose' :: Options -> Bool
verbose' Options {..} = verbose

build :: Options
build = Options {..}
  where
    verbose = True
    output = "x"

use :: Options -> String
use Options { level = 3, .. } = output
use Options {..} = ""
