-- flags: -Wredundant-record-wildcards
{-# LANGUAGE RecordWildCards #-}

module RedundantRecordWildcard where

data P = P { x, y :: Int }

f :: P -> Int
f P {x = a, y = b, ..} = a + b
