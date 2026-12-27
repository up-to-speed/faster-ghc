-- flags: -Wall
module MisplacedHeaderPragmas where

{-# OPTIONS_HADDOCK hide #-}
{-# INCLUDE <math.h> #-}
x :: Int
x = 1
