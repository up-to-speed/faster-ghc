{-# LANGUAGE Haskell2010, RankNTypes, TypeFamilies, TypeOperators, FlexibleContexts, UndecidableSuperClasses #-}
-- | The equality in the class's context makes a cycle. GHC breaks it with a variable of its own, gives that variable a value, and then writes to it once more. So the inferred
-- type of `wrap` has GHC's variable in it, `cbv`.
module Cycle where

import Data.Kind (Type)

class b ~ Body b Int => Disamb b where
  type Body b :: Type -> Type

newtype Any = Any { un :: forall b. Disamb b => IO b }

wrap x = Any x
