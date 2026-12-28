-- flags: -fprint-explicit-kinds -fprint-explicit-foralls -fprint-explicit-runtime-reps -fprint-equality-relations -fprint-redundant-promotion-ticks -fprint-potential-instances
{-# LANGUAGE DataKinds, PolyKinds, TypeFamilies #-}
-- Types with all that messages usually leave out
module AllPrintingOptions where

import Data.Proxy

data Nat = Zero | Next Nat

data Vec (n :: Nat) a = Vec [a]

wrong :: Vec ('Next 'Zero) Int
wrong = Proxy

list :: Proxy '[ 'Zero, 'Next 'Zero ]
list = Vec "a"

same :: (a ~ b) => a -> b -> Bool
same x y = x

shown = show (read "1")
