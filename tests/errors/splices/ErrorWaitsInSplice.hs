{-# LANGUAGE TemplateHaskell #-}
{-# OPTIONS_GHC -fdefer-type-errors #-}
-- The splice runs now, so the error can't wait until the program does.
module ErrorWaitsInSplice where

count = $([d| size = 3 |])
