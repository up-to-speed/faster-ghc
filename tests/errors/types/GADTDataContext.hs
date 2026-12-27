{-# LANGUAGE DatatypeContexts #-}

module GADTDataContext where

data Eq a => T a where
  MkT :: a -> T a
