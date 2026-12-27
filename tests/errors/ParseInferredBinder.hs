{-# LANGUAGE PolyKinds #-}
module ParseInferredBinder where

import Data.Kind (Type)

data T :: forall a {k} -> k -> Type
