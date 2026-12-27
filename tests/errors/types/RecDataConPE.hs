{-# LANGUAGE DataKinds #-}

module RecDataConPE where

import Data.Proxy

data T = A | B (Proxy 'A)
