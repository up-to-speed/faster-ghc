module DuplicateInstances where

class C a where
  op :: a -> Int

instance C Int where
  op x = x

instance C Int where
  op _ = 0

instance C [a] where
  op _ = 0

instance C [b] where
  op _ = 1

instance Show (a -> b) where
  show _ = "f"

instance Show (c -> d) where
  show _ = "g"
