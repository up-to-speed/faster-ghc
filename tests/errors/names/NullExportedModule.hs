-- flags: -Wall
module NullExportedModule (x, module Data.IORef) where

import qualified Data.IORef

x :: IO (Data.IORef.IORef Int)
x = Data.IORef.newIORef 1
