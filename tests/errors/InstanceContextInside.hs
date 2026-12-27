module InstanceContextInside where

class C a where
  m :: a -> a

instance (Eq a => C [a]) where
  m x = x

instance ((C (Maybe a))) where
  m x = x
