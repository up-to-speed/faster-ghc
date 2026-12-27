{-# LANGUAGE PackageImports #-}
module Packs where

import "containers" Data.Map (Map)
import qualified Data.ByteString as B
import Side

type Both = (Map Int Int, B.ByteString)
