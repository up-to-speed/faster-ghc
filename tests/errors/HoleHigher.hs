{-# LANGUAGE RankNTypes #-}
module HoleHigher where

apply :: (forall a. [a] -> Int) -> String -> Int
apply f s = f _

run :: Int
run = apply _ "x"
