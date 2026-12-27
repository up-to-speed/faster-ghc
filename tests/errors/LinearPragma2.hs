{-# LANGUAGE LinearTypes, DataKinds, KindSignatures, GADTs #-}
module LinearPragma2 where
import GHC.Exts (Multiplicity (..))

data C a = forall (p :: Multiplicity). C (a %p -> a)

f :: C a -> C a
f b = C (\x -> case b of C g -> g x)

h :: forall a (p :: Multiplicity) b. (a %p -> a) -> C a -> b
h x (C g) = g

i :: forall a (p :: Multiplicity) b. (a %p -> a) -> C a -> b
i x = case x of y -> y
