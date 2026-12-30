{-# LANGUAGE TemplateHaskell #-}
module Splice where
four :: Int
four = $([| 2 + 2 |])
