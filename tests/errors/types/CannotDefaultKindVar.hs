{-# LANGUAGE DataKinds, NoPolyKinds #-}

module CannotDefaultKindVar where

import Data.Functor.Compose
import Data.Proxy

p = Proxy :: Proxy 'Compose
