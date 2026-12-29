{-# LANGUAGE ScopedTypeVariables, TypeApplications, AllowAmbiguousTypes, DataKinds, KindSignatures #-}
module Proxies where

import GHC.TypeLits
import Data.Proxy

class Named a where
  nameOf :: String

instance Named Int where
  nameOf = "Int"

both :: forall a b. (Named a, Named b) => String
both = nameOf @a ++ nameOf @b

a :: String
a = both @Int

b :: String
b = nameOf

c :: String
c = nameOf @Bool

newtype Mod (n :: Nat) = Mod Integer

make :: forall n. KnownNat n => Integer -> Mod n
make k = Mod (k `mod` natVal (Proxy :: Proxy m))

d :: Mod 7
d = make 3 :: Mod 5

e :: Integer
e = natVal (Proxy @(3 + "a"))
