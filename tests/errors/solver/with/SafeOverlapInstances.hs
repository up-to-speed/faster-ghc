{-# LANGUAGE Safe, MultiParamTypeClasses, FlexibleInstances #-}
module SafeOverlapInstances where

class Convert a b where
  convert :: a -> b

instance {-# OVERLAPS #-} Convert [Int] String where
  convert _ = "numbers"
