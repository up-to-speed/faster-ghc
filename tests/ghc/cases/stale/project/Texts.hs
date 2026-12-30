{-# LANGUAGE AllowAmbiguousTypes, DataKinds, TypeFamilies #-}
-- Names that are made of texts in types: a NUL, a surrogate, control characters in front of digits and letters, a quote, characters of two to four bytes
module Texts where
import Data.Kind
import GHC.TypeLits
class Named (a :: Symbol) where number :: Int
instance Named "a\0b" where number = 1
instance Named "\xDC00" where number = 2
instance Named "\SO\&H\1\&2\"\\" where number = 3
instance Named "\233\8728\120120" where number = 4
instance Named "" where number = 5
type family Of (a :: Symbol) :: Type
type instance Of "a\0b" = Int
type instance Of "\xD800\xDFFF" = Bool
data family Data (a :: Symbol)
data instance Data "\0" = Data
