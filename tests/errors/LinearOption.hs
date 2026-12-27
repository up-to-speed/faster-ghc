-- flags: -XLinearTypes
{-# LANGUAGE DataKinds, KindSignatures, GADTs #-}
module LinearOption where
import GHC.Exts (Multiplicity (..))

f :: forall (m :: Multiplicity) a. a %m -> a
f x = g x

g :: a -> a
g x = x

h :: (a %m -> a) -> Int -> b
h x n = n

k :: forall a (m :: Multiplicity). (a %m -> a) %1 -> Int %1 -> Bool
k x n = (x, n)

data T a where { MkT :: a %1 -> T a; MkU :: a -> T a }
j = MkT :: Int
j2 = MkU :: Int
