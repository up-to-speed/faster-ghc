{-# LANGUAGE TemplateHaskell, RoleAnnotations, TypeFamilies #-}
-- A quotation of the wrong type: after renaming its declarations stand in another order.
module SpliceQuotedGroup where

import Data.Kind (Type)

mixed :: Int
mixed = [d|
  f :: Int -> Int
  f = g
  data T a = T a | U deriving Eq
  type role T representational
  type S :: Type -> Type
  type S a = [a]
  infixl 3 %%
  x %% y = x + y :: Int
  g x = f x
  class C a where { op :: a -> a; op = id }
  instance C Int
  deriving instance Show a => Show (T a)
  type family F a
  type instance F Int = Bool
  {-# DEPRECATED g "gone" #-}
  {-# RULES "f" forall x. f x = x #-}
  default (Int)
  foreign import ccall "sin" c_sin :: Double -> Double
  |]

none :: Bool
none = [d| |]
