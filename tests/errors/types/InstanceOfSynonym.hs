{-# LANGUAGE ConstraintKinds #-}

module InstanceOfSynonym where

type C a = (Eq a, Show a)

data T = T

instance C T
