-- flags: -Wall
module WarnDeprecated (new, old, Old (..)) where

{-# DEPRECATED old "use new" #-}
old :: Int
old = 3

new :: Int
new = old

data Old = Old Int
{-# WARNING Old "don't" #-}

useOld :: Old -> Int
useOld (Old n) = n + old
