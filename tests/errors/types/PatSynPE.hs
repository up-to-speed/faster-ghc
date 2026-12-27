{-# LANGUAGE PatternSynonyms, DataKinds #-}

module PatSynPE where

import Data.Proxy

pattern P = True

f :: Proxy P
f = Proxy
