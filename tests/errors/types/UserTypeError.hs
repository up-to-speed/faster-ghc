{-# LANGUAGE DataKinds #-}

module UserTypeError where

import GHC.TypeLits

f :: TypeError (Text "do not use f")
f = undefined
