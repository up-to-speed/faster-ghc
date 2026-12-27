module Loop where

import {-# SOURCE #-} Other (Tail)

data List = End | Cell Int Tail

ends :: List -> Bool
ends End = True
ends _ = False
