{-# LANGUAGE TemplateHaskell #-}
-- | A module of the package whose splice runs the code of another one
module Label where

import Pack

label :: String
label = $(version)
