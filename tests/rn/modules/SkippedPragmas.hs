{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
-- GHC skips these pragmas like comments, but applies the layout rule where they stand.
module SkippedPragmas where
{-# HLINT ignore "a" #-}
import Data.List

main :: IO ()
main = do
  {-# COLUMN 1000 #-}print "Hello"  {-# NONEXISTENTPRAGMA #-}
  {-# HLINT ignore "b" #-} print (sort "world")
  print go
  where
    {-# HLINT ignore "c" #-}
    go :: Int
    go = 1
{-# HLINT ignore "d" #-} other = 'o'
