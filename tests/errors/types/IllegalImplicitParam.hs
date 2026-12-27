{-# LANGUAGE ImplicitParams #-}

module IllegalImplicitParam where

class (?x :: Int) => C a where
  c :: a
