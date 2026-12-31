{-# OPTIONS_GHC -O #-}
-- | Functions that are called directly, with all their arguments
module Known where

import Unknown
import Wrap1
import Wrap2
import Wrap3

fast1 :: Shown -> Int -> N1 -> IO ()
fast1 _ a _ = print a
{-# OPAQUE fast1 #-}

fast2 :: Shown -> Int -> N2 -> IO ()
fast2 _ a _ = print a
{-# OPAQUE fast2 #-}

fmany :: Shown -> Int -> Int -> Int -> Int -> N1 -> N2 -> N3 -> IO ()
fmany _ a _ _ _ _ _ _ = print a
{-# OPAQUE fmany #-}
