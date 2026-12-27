{-# OPTIONS_GHC -O #-}
-- | Two modules that need each other: the functions that worker/wrapper makes in Ring aren't in its hs-boot file.
module Link (Link(..), total) where

import {-# SOURCE #-} Ring (Ring, turns)

data Link = Link { size :: !Int, inner :: Maybe Ring }

total :: [Link] -> Int
total = go 0
  where
    go n [] = n
    go n (Link s r : ls) = go (n + s + maybe 0 (\x -> turns x s) r) ls
