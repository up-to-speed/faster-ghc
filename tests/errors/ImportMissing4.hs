{-# LANGUAGE PackageImports #-}
module ImportMissing4 where

import "containers" Data.Lisst
import "containers" Data.List
import "nopackage" Data.List
import "base" Data.Map
import {-# SOURCE #-} Data.List
import {-# SOURCE #-} Foo

h :: Int
h = 1
