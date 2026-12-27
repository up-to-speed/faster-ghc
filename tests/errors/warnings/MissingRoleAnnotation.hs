-- flags: -Wmissing-role-annotations
module MissingRoleAnnotation where

data T a b = MkT a

class C a where
  c :: a -> Int
