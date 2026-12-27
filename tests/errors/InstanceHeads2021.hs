{-# LANGUAGE TypeFamilies #-}
module InstanceHeads2021 where

import Data.Coerce (Coercible)
import Data.Typeable (Typeable)

class C a

type family F a

instance C (F Int)
instance C (Maybe (F Bool))
instance C (forall a. a)
instance Typeable Bool
instance Coercible Int Bool
instance Int ~ Bool
instance Maybe Int
instance Num (Show a => a)
