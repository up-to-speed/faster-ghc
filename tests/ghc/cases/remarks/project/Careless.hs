{-# LANGUAGE Safe #-}
module Careless where

import Data.Maybe
import System.IO.Unsafe (unsafePerformIO)
import qualified Data.Sequence as Seq

now :: IO a -> a
now = unsafePerformIO
