{-# LANGUAGE OverloadedRecordDot #-}
-- | The type that the compiler finds has a constraint for each field. GHC lists that for @time@ first: a package has this name, so GHC met the word before it
-- read the module.
module Ropes.Marks where

marks r = (r.place, r.time)
