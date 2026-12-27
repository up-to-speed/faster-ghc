{-# LANGUAGE TemplateHaskell, StaticPointers #-}

module IllegalStaticFormInSplice where

import GHC.StaticPtr

f = $(let _ = staticKey (static 'a') in [| 1 |])
