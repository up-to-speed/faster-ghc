-- flags: -Wunused-record-wildcards
{-# LANGUAGE RecordWildCards #-}

module UnusedRecordWildcard where

data P = P { x, y :: Int }

f :: P -> Int
f P {..} = 1
