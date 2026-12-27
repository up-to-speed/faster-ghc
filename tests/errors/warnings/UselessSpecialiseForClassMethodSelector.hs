-- flags: -fspecialise
module UselessSpecialiseForClassMethodSelector where

import Data.String

{-# SPECIALISE fromString :: String -> ShowS #-}

instance IsString (a -> b) where
  fromString = undefined
