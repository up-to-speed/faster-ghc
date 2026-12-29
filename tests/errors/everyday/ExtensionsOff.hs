{-# LANGUAGE Haskell2010 #-}
module ExtensionsOff where

data R = R { a :: Int, b :: Int }

f R {..} = a
g = \case { 0 -> 1; _ -> 2 }
