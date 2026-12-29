-- | A class with instances that another module reads.
module Converts where

class Convert a b where convert :: a -> b
instance Convert Int [a] where convert _ = []
instance Convert Bool (Maybe a) where convert _ = Nothing
instance Convert Char (Either a a) where convert _ = error "none"
