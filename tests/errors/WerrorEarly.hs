{-# LANGUAGE Haskell2010, DatatypeContexts #-}
{-# OPTIONS_GHC -Werror #-}
module WerrorEarly (T (..), b) where

import qualified Data.Map as M

data Eq a => T a = T a

class C a where
    {-# MINIMAL a | b #-}
    a :: a -> a
    b :: a -> a
