module NonCanonicalMonoid where

newtype Total = Total Int

instance Semigroup Total where
  (<>) = mappend

instance Monoid Total where
  mempty = Total 0
  mappend (Total a) (Total b) = Total (a + b)
