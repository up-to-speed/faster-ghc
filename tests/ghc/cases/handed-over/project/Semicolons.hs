{-# LANGUAGE GADTs #-}
-- | One semicolon too many for GHC
module Semicolons where

data Number where { One :: Number ; Two :: Number ; ; }
