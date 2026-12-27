{-# LANGUAGE OverloadedRecordDot #-}

module RecordDotMisspelt where

data P = P { name :: String, size :: Int }

f :: P -> String
f p = p.nam ++ show p.size.width
