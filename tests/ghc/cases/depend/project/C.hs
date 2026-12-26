module C where
import A.B
import {-# SOURCE #-} D
g :: T -> Int
g t = size t + h t
