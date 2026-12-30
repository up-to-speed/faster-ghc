{-# LANGUAGE FlexibleContexts, TypeFamilies #-}
module Boxed (Boxable (..), Boxed (..)) where

import Stored

class Boxable a where
    type Rep a
    rep :: a -> Rep a

newtype Boxed a = Boxed (Stored (Rep a))
