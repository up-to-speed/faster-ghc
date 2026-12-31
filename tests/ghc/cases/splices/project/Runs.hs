{-# OPTIONS_GHC -O #-}
{-# LANGUAGE TemplateHaskell #-}
-- | The argument of the function that the splice makes becomes a binding at the top, under its made-up name.
module Runs (run, runAll) where

import Runners

run :: [Int] -> [Int]
run = $runner Config { begin = 3, mode = \n -> if n > 5 then n - 5 else n, finish = \n rest -> n : rest }

runAll :: [[Int]] -> [[Int]]
runAll = map ($runner Config { begin = 0, mode = \n -> n * 2, finish = \n rest -> rest ++ [n] })
