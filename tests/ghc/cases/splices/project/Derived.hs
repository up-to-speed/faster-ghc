{-# OPTIONS_GHC -O #-}
{-# LANGUAGE DeriveAnyClass, DerivingVia, FlexibleContexts, StandaloneDeriving, TemplateHaskell, UndecidableInstances #-}
-- | Instances whose type variables a splice has named: the dictionaries' unfoldings show these names.
module Derived where

import Via

newtype Boxed b = Boxed (Maybe b)
newtype Other b = Other b

class Sized a where
    small, large :: a -> Int
    small _ = 1
    large _ = 2

class Single a where
    single :: a -> Int
    single _ = 1

via ''Eq ''Boxed
via ''Show ''Boxed
via ''Sized ''Boxed
via ''Single ''Boxed
viaAny ''Sized ''Other
viaAny ''Single ''Other
