{-# LANGUAGE TemplateHaskell #-}
module Main where

import Pack

main :: IO ()
main = putStrLn $(version)
