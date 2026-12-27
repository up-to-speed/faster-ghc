-- flags: -this-package-name mypkg
{-# LANGUAGE PackageImports #-}
module ImportOwnName where

import "mypkg" Foo
import "this" Foo

h :: Int
h = 1
