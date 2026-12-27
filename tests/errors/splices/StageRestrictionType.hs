{-# LANGUAGE TemplateHaskell #-}

module StageRestrictionType where

import Data.Proxy

f :: forall a. a -> ()
f _ = $(const [| () |] (Proxy :: Proxy a))
