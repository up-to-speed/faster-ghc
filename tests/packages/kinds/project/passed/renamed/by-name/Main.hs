{-# LANGUAGE PackageImports #-}
-- | The library's module, although the program's own folders have a module of that name too.
module Main (main) where

import "renamed" Renamed

main :: IO ()
main = putStrLn (title ++ show sizes)
