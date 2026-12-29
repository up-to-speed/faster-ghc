-- needs: BootFieldClash.hs-boot
{-# LANGUAGE DuplicateRecordFields #-}
-- The hs-boot file declares a function that two record fields could be.
module BootFieldClash where

data Account = Account { owner :: Int, balance :: Int }

data Invoice = Invoice { owner :: Int, due :: Int }
