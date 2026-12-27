module PatersonInstance where

class C a

instance C (f a) => C [a]

instance (Show a, Show a) => C (Maybe a)
