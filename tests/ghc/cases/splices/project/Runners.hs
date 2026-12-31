{-# OPTIONS_GHC -O #-}
{-# LANGUAGE TemplateHaskell #-}
module Runners (Config (..), runner) where

import Language.Haskell.TH

data Config = Config { begin :: Int, mode :: Int -> Int, finish :: Int -> [Int] -> [Int] }

-- | A function whose arguments have made-up names
runner :: ExpQ
runner = do
    config <- newName "x"
    input <- newName "x"
    lamE [varP config, varP input] [| drive $(varE config) $(varE input) |]

drive :: Config -> [Int] -> [Int]
drive config input = foldr (\n rest -> finish config (mode config (n + begin config)) rest) [] input
{-# NOINLINE drive #-}
