{-# LANGUAGE Safe #-}
module SafeImports where

import System.IO.Unsafe (unsafePerformIO)
import Data.List (sort)
import GHC.Exts
import Unsafe.Coerce

x :: Int
x = 3
