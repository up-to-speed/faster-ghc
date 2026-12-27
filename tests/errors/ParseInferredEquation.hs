{-# LANGUAGE TypeFamilies #-}
module ParseInferredEquation where

type family F a where
  forall {a}. F [a] = a
