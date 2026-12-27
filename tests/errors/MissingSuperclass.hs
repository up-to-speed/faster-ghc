module MissingSuperclass where

data T = T
instance Ord T where
  compare _ _ = EQ

newtype P a = P a
instance Monad P where
  P x >>= f = f x

data U = U
instance Monoid U where
  mempty = U
