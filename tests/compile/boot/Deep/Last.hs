module Deep.Last where
import {-# SOURCE #-} Node (Node, size, start)
last_ :: Node a -> Int
last_ n = size n - size start
