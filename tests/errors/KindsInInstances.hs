module KindsInInstances where

instance Functor Int where
  fmap = undefined

instance Show Maybe where
  show _ = ""

instance Monad (Either Int Int) where
  (>>=) = undefined

data T a = T a

instance Eq T where
  _ == _ = True
