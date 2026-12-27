module Warned where

{-# WARNING risky "It may crash." #-}
risky :: Int
risky = 1

{-# WARNING in "x-partial" partial ["It isn't total.", "Use another one."] #-}
partial :: Int
partial = 1

{-# DEPRECATED old "Use new." #-}
old :: Int
old = 1

{-# WARNING T "Not finished." #-}
data T = T
