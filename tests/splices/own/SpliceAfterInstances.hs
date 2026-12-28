{-# LANGUAGE DeriveAnyClass, DeriveGeneric, DeriveTraversable, DerivingVia, PolyKinds, StandaloneDeriving, TemplateHaskell, TypeFamilies #-}
-- Instances from before a splice keep the kinds that GHC writes for them: `Rep1 @(TYPE LiftedRep) Before`, not `Rep1 @Type Before`.
module SpliceAfterInstances where

import Data.Kind (Type)
import GHC.Generics (Generic, Generic1)

newtype Before a = Before { before :: a } deriving stock (Functor, Generic, Generic1)

class Shape (f :: k -> Type) where
    data Part f :: Type
    size :: f a -> Int
    size _ = 1

deriving stock instance Eq a => Eq (Before a)
instance Shape Before where data Part Before = Whole

$(return [])

newtype After a = After (Before a) deriving stock (Functor, Generic, Generic1)
instance Shape After where newtype Part After = OfAfter (Part Before)

two :: Int
two = $([| size (Before 'x') + 1 |])

newtype Third f a = Third (f (After a)) deriving stock (Generic, Generic1)

$(return [])

newtype Fourth a = Fourth { fourth :: [a] }
    deriving stock (Generic, Generic1)
    deriving (Semigroup, Monoid) via [a]
