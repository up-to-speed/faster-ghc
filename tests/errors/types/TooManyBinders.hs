module TooManyBinders where

import Data.Kind

type T :: Type -> Type
data T a b = MkT a
