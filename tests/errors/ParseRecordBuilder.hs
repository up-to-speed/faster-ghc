{-# LANGUAGE PatternSynonyms #-}
module ParseRecordBuilder where

pattern Point { px, py } <- (px, py) where
  Point { px = a, py = b } = (a, b)
