module Other where

import Loop

newtype Tail = Tail List

long :: Tail -> Bool
long (Tail l) = not (ends l)
