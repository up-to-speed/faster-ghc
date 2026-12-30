{-# LANGUAGE OverloadedRecordDot #-}
-- | As "Ropes.Marks", with a field that is called like another package.
module Ropes.Stamps where

stamps r = (r.knot, r.binary, r.time)
