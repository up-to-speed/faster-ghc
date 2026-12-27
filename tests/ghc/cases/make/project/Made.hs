{-# LANGUAGE TemplateHaskell #-}
module Main where

import Maker

main :: IO ()
main = print $(made 3)
