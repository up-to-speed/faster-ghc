-- flags: -fpackage-trust -distrust-all-packages
{-# LANGUAGE Safe #-}

module CannotImportFromUntrustedPackage where

import Data.List

f :: [Int] -> [Int]
f = sort
