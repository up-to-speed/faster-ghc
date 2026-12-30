{-# LANGUAGE TypeFamilies #-}
module Flake (Flake (..)) where

import Boxed

newtype Flake t = Flake Int

instance Boxable (Flake t) where
    type Rep (Flake t) = Int
    rep (Flake n) = n
