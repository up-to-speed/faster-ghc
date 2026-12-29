{-# LANGUAGE FlexibleContexts, UndecidableInstances #-}
module Fix where

import Kind
import Sort

newtype Fix f = Fix (f (Fix f))

instance Sort (f (Fix f)) => Sort (Fix f) where sort (Fix x) = sort x

instance Kind (f (Fix f)) => Kind (Fix f) where
    kind (Fix x) = kind x
    kinds (Fix x) = kinds x

instance Sort a => Sort (Maybe a) where sort = maybe 0 sort

instance Kind a => Kind (Maybe a) where
    kind = maybe 0 kind
    kinds = maybe [] kinds
