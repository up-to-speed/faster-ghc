module NestedForallsInstance where

class C a

instance forall a. forall b. C (Either a b)

deriving instance Eq a => (Show a => Show (T a))

data T a = MkT a
