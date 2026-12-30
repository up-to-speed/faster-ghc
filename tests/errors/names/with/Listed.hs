module Listed ({-# WARNING "one" #-} Shape (Round, Square), {-# WARNING "two" #-} Colour (..), {-# DEPRECATED "three" #-} size) where

data Shape = Square | Round

data Colour = Red

size :: Int
size = 1
