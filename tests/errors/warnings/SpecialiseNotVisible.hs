-- flags: -fspecialise
module SpecialiseNotVisible where

import Text.Read

{-# SPECIALISE readEither :: String -> Either String Int #-}
