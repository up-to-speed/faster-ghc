{-# OPTIONS_GHC -O #-}
{-# LANGUAGE KindSignatures, TypeFamilies #-}
module Cells (Cell (..), CellOf, InIO, newCell) where

import Data.IORef (IORef, newIORef)
import Data.Kind (Type)

newtype Cell s k v = Cell (IORef [(k, v)])

type family World (m :: Type -> Type) :: Type
type instance World IO = ()

type InIO (table :: Type -> Type -> Type -> Type) k v = table (World IO) k v
type CellOf k v = InIO Cell k v

newCell :: IO (CellOf k v)
newCell = Cell <$> newIORef []
{-# INLINE newCell #-}
