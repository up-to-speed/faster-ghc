{-# LANGUAGE TypeFamilies, DataKinds #-}

module FamDataConPE where

import Data.Proxy

data family F
data instance F = MkF

f :: Proxy 'MkF
f = Proxy
