{-# LANGUAGE OverloadedRecordDot #-}

module RecordDotMissingField where

data P = P { name :: String }

f :: P -> Int
f p = p.size
