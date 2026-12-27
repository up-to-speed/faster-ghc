module ParseTypeSplice3 where

data T = T $(t)
data U = $(t) :+ Int
