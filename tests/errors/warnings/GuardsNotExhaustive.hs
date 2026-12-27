-- flags: -Wall
{-# LANGUAGE MultiWayIf #-}

module GuardsNotExhaustive where

f :: Int -> Int
f x = if
  | x > 1 -> 1
  | x < 0 -> 2
