{-# LANGUAGE GADTs #-}
-- | Checks patterns whose fields have a synonym as their type while type variables of other constructors still wait for their numbers.
module Wildcards where
import Language.Haskell.TH.Syntax (Lit (..))

data Op where
  One :: Maybe a -> Op
  Two :: Either a b -> Op

-- GHC never reads what `Rational` stands for.
precise :: Lit -> Bool
precise (IntegerL n) = n > 0
precise (RationalL _) = True
precise _ = False

-- Comes first in the desugarer. The checker tries `One` and `Two` with new type variables that nothing looks at.
arity :: Maybe Op -> Int
arity (Just (One _)) = 1
arity (Just (Two _)) = 2
arity Nothing = 0
