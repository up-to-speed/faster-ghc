{-# LANGUAGE ImplicitParams #-}

module IllegalImplicitParamInstance where

data T = T
instance (?x :: Int) => Show T where
  show _ = show ?x
