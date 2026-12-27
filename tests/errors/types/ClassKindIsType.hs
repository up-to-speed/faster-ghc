module ClassKindIsType where

import Data.Kind

type C :: Type -> Type
class C a
