-- | What a splice in "Data.Shape.Embedded" runs.
module Data.Shape.Greeting (greeting) where

greeting :: Int -> String
greeting n = unwords (replicate n "hello")
