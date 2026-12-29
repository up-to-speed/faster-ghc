-- @cpp
{-# OPTIONS_GHC -F -pgmF ./turn #-}
module Kept (kept) where
kept, __LINE__ :: Int
kept = __LINE__ + @answer
__LINE__ = 1
