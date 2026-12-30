{-# LANGUAGE GADTs #-}
-- | GHC takes a semicolon more than it needs before a constructor of a GADT.
module Semicolons (Number (..), Shape (..)) where

data Number where { ; One :: Number ;; Two :: Number ; }

data Shape where
  Dot :: Shape ;
  Line :: Int -> Shape ;
