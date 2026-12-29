{-# LANGUAGE Haskell2010 #-}
module ExtensionsOffGadt where

data T a where
  I :: Int -> T Int
