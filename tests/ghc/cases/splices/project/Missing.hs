{-# LANGUAGE TemplateHaskell #-}
module Missing where

import Tools

missing :: String
missing = $(contents "nothing.txt")
