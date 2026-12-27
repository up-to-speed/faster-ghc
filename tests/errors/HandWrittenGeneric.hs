{-# LANGUAGE Haskell2010, DataKinds, MultiParamTypeClasses, FlexibleInstances #-}
module HandWrittenGeneric where

import GHC.Generics
import GHC.Records

data T = T { x :: Int }

instance Generic T

instance HasField "x" T Int where
  getField _ = 1

instance HasField "y" T Int where
  getField _ = 1

instance HasField "z" (Maybe a) Int where
  getField _ = 1

instance HasField "z" a Int where
  getField _ = 1
