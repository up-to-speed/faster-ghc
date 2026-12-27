{-# LANGUAGE DataKinds #-}

module ConstrainedDataConPE where

import Data.Proxy

data T a where
  MkT :: Show a => a -> T a

f :: Proxy ('MkT 'True)
f = Proxy
