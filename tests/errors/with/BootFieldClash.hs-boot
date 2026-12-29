{-# LANGUAGE DuplicateRecordFields #-}
module BootFieldClash where

data Account

owner :: Account -> Int
