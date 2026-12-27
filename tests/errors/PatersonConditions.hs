module PatersonConditions where

class C a
class D a b

instance C (f a) => C [f a]
instance (C [[a]]) => C [a]
instance (D a a) => C (Maybe a)
instance (C (f (g a))) => C (Either (f a) (g a))
