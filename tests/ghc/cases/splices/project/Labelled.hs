{-# LANGUAGE DataKinds, TemplateHaskell, TypeOperators #-}
-- | The same names as types, first in a quotation and then in a declaration, in another order.
module Labelled (Second, First, Third, Three (..)) where

import Fields

same [d|
  type Second = "second" :-> Int
  type First = "first" :-> Bool
  type Third = "third" :-> Char
  |]

newtype Three = Three ("first" :-> Bool, "second" :-> Int, "third" :-> Char)
