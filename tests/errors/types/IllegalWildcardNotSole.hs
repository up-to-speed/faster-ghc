module IllegalWildcardNotSole where

data T a = MkT a

deriving instance (Eq a, _) => Eq (T a)
