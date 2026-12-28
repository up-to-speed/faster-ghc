{-# LANGUAGE AllowAmbiguousTypes, DataKinds, FlexibleContexts, FlexibleInstances, MultiParamTypeClasses, OverloadedLabels #-}
{-# LANGUAGE ScopedTypeVariables, TypeApplications, TypeFamilies, TypeOperators, UndecidableInstances #-}
-- | A record with its fields in the order of their names. GHC makes the text of a label when something first looks at it, and it goes through what it still
-- has to solve in the order of these texts.
module Labelled where

import Data.Kind (Type)
import Data.Proxy (Proxy (..))
import GHC.OverloadedLabels (IsLabel (..))
import GHC.TypeLits

infix 6 :=
data (l :: Symbol) := t = Proxy l := t

instance l ~ k => IsLabel l (Proxy k) where fromLabel = Proxy

type family Sort (fs :: [Type]) :: [Type] where
    Sort '[] = '[]
    Sort (f : fs) = Insert f (Sort fs)

type family Insert (f :: Type) (fs :: [Type]) :: [Type] where
    Insert f '[] = '[f]
    Insert (l := t) ((k := u) : fs) = Beside (CmpSymbol l k) (l := t) (k := u) fs

type family Beside (o :: Ordering) (f :: Type) (g :: Type) (fs :: [Type]) :: [Type] where
    Beside 'LT f g fs = f : g : fs
    Beside o f g fs = g : Insert f fs

type family Place (l :: Symbol) (fs :: [Type]) :: Nat where
    Place l ((l := t) : fs) = 0
    Place l (f : fs) = 1 + Place l fs

type family Length (fs :: [Type]) :: Nat where
    Length '[] = 0
    Length (f : fs) = 1 + Length fs

data Record (fs :: [Type]) = Record [(Integer, Integer)]

-- | Where each field of the first list is in the second one.
class Places (fs :: [Type]) (all :: [Type]) where places :: [Integer]
instance Places '[] all where places = []
instance (KnownNat (Place l all), KnownSymbol l, Places fs all) => Places ((l := t) : fs) all where
    places = natVal (Proxy :: Proxy (Place l all)) : places @fs @all

none :: Record '[]
none = Record []

infixr 5 &
(&) :: forall l t fs. (KnownNat (Length fs), KnownNat (Place l (Sort ((l := t) : fs))), Places fs (Sort ((l := t) : fs)))
    => (l := t) -> Record fs -> Record (Sort ((l := t) : fs))
_ & Record old = Record ((natVal (Proxy :: Proxy (Length fs)), natVal (Proxy :: Proxy (Place l (Sort ((l := t) : fs))))) : zip (map fst old) (places @fs @(Sort ((l := t) : fs))))

person :: Record (Sort '["name" := Int, "age" := Int, "mail" := Bool, "home" := Char, "car" := Int])
person = #name := 1 & #age := 2 & #mail := True & #home := 'h' & #car := 5 & none
