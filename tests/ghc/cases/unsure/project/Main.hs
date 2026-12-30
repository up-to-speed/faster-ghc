{-# LANGUAGE CPP #-}
module Main (main) where

import Digraph
#if __has_include(<unistd.h>)
import Posix
#else
import Missing
#endif

main :: IO ()
main = do
  putStrLn posix
  print digraph
