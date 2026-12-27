{-# LANGUAGE DuplicateRecordFields #-}
module ExportOtherParent (A (x), B (..), E (y, z)) where

data A = MkA
data B = MkB { x :: Int }
data C = MkC { x :: Int }
data D = MkD { x :: Int, y :: Bool }

data E = MkE { z :: Int }
