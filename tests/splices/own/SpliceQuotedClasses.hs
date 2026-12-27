{-# LANGUAGE TemplateHaskell, TypeFamilies, TypeFamilyDependencies, FunctionalDependencies, DerivingStrategies, DerivingVia, DefaultSignatures, DeriveAnyClass #-}
-- Classes, instances and type families declared in a quotation, as messages show them
module SpliceQuotedClasses where

import Data.Kind (Type)
import Language.Haskell.TH

classes :: Q [Dec]
classes = [d|
  class Empty a
  class (Eq a, Show a) => Shape a b | a -> b, b -> a where
    type Side a
    type Side a = Int
    data Corner a :: Type
    area, size :: a -> Int
    area = size
    {-# MINIMAL area | size #-}
  class Eq a => Sized a where
    infixl 4 `sized`
    sized :: a -> Int
    default sized :: Show a => a -> Int
    sized = length . show
  class a `Near` b where near :: a -> b -> Bool
  type family Open a
  type family Result a = r | r -> a
  type family Closed a :: Type where
    Closed Int = Bool
    forall a. Closed [a] = a
    Closed a = a
  data family Table k v
  type instance Open Int = Bool
  data instance Table Int v = Nothing' | Full v deriving Show
  newtype instance Table Bool v = One { one :: v }
  instance Shape Int Bool where
    type Side Int = Bool
    data Corner Int = Corner Int
    area = id
    {-# INLINE area #-}
    size x = x
  instance {-# OVERLAPPING #-} Show a => Empty [a]
  deriving stock instance Show (Corner Int)
  deriving via Int instance Empty Bool
  wrong :: Missing
  wrong = 1
  |]
