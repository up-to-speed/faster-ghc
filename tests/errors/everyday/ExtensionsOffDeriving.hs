{-# LANGUAGE Haskell2010 #-}
module ExtensionsOffDeriving where

import GHC.Generics

data A a = A a deriving (Functor, Generic)
newtype N = N Int deriving (Num)
data B = B deriving stock Show
deriving instance Eq B
