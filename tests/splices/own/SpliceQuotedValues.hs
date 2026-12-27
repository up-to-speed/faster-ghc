{-# LANGUAGE TemplateHaskell, PatternSynonyms, ViewPatterns #-}
-- Values, pragmas and foreign declarations in a quotation, as messages show them
module SpliceQuotedValues where

import Foreign.Ptr (FunPtr)
import Language.Haskell.TH

values :: Q [Dec]
values = [d|
  f, g :: Int -> Int
  f 0 = 1
  f n | n > 1, even n = g n
      | otherwise = let m = n in m
  g = f
  infixr 5 +++
  (+++) :: [a] -> [a] -> [a]
  xs +++ ys = xs ++ ys
  (a, b) = (1 :: Int, 'c')
  default (Int, Double)
  foreign import ccall unsafe "math.h sin" c_sin :: Double -> Double
  foreign import ccall "wrapper" wrap :: IO () -> IO (FunPtr (IO ()))
  foreign export ccall g :: Int -> Int
  {-# RULES "f/g" [~1] forall x. f (g x) = x; "other" forall (x :: Int). g x = f x #-}
  {-# WARNING f, g "don't" #-}
  {-# DEPRECATED a ["old", "older"] #-}
  {-# WARNING in "x-partial" b "partial" #-}
  {-# ANN f "note" #-}
  {-# ANN module "whole" #-}
  {-# NOINLINE f #-}
  {-# SPECIALISE (+++) :: String -> String -> String #-}
  pattern Zero :: Int
  pattern Zero = 0
  pattern Both x y <- (x, y) where Both x y = (x, y)
  $(pure [])
  pure []
  wrong :: Missing
  wrong = 1
  |]
