{-# LANGUAGE DataKinds #-}

module ClassPE where

import Data.Proxy

class C (a :: Proxy C)
