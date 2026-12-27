{-# OPTIONS_GHC -O #-}
{-# LANGUAGE NoStarIsType, PolyKinds, DataKinds, KindSignatures, ScopedTypeVariables, TypeApplications, AllowAmbiguousTypes, GADTs, TypeOperators #-}
-- | The names of rules for copies have types in them, printed as the module's extensions say.
module Kinds (named, both, Showy(..), Tagged(..), sizes, describe) where

import Data.Kind (Type)
import Data.Proxy
import Data.Typeable
import GHC.TypeLits

class Showy (f :: k) where showy :: Proxy f -> String
instance Showy (3 :: Nat) where showy _ = "three"
instance Showy Maybe where showy _ = "Maybe"
instance Showy Int where showy _ = "Int"

newtype Tagged (t :: k) a = Tagged a

named :: forall k (f :: k) a. (Showy f, Show a) => Int -> Tagged f a -> String
named n t@(Tagged a) | n > 0 = named (n - 1) t ++ showy (Proxy :: Proxy f) | otherwise = show a

both :: String
both = named 2 (Tagged 'x' :: Tagged (3 :: Nat) Char) ++ named 3 (Tagged True :: Tagged Maybe Bool) ++ named 1 (Tagged () :: Tagged Int ())

sizes :: forall (n :: Nat) (f :: Type -> Type). (KnownNat n, Typeable f) => Proxy (f (Proxy (n * 2))) -> (Integer, String)
sizes _ = (natVal (Proxy @n), show (typeRep (Proxy @f)))

describe :: forall a. Typeable a => a -> Either String Int
describe x = case eqT @a @Int of { Just Refl -> Right x; Nothing -> case cast x of { Just s -> Left s; Nothing -> Left (show (typeOf x)) } }
