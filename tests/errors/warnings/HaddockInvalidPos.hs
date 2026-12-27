-- flags: -haddock -Winvalid-haddock
module HaddockInvalidPos where

f :: Int -- ^ the number
f = 1 -- ^ one

g = case f of
  -- | the first
  1 -> 2
  _ -> 3
