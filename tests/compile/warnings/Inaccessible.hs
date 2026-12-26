{-# LANGUAGE DataKinds, GADTs, ImpredicativeTypes, PolyKinds, RankNTypes, TypeFamilies #-}
-- | Matches that no value reaches, because the types can't be equal
module Inaccessible where

import Data.Coerce (Coercible)
import Data.Kind (Type)
import qualified Data.Monoid as M
import qualified Data.Semigroup as S

data T a where
  TInt :: T Int
  TList :: b -> T [b]
  TFun :: T (b -> c)
  TMaybe :: (a ~ Maybe b) => b -> T a
  TFirst :: T (M.First Int)
  TPair :: a -> b -> T (a, b)

twoConstructors :: T Int -> ()
twoConstructors (TList _) = ()
twoConstructors _ = ()

long :: x -> T [x] -> Int -> ()
long _ TFun _ = ()
long y (TMaybe z) n = seq z ()
long y _ n = ()

pair :: a -> T (Maybe a) -> [a] -> (a, Int)
pair x (TPair y _) xs | n <- length xs = (x, n)
pair x _ _ = (x, 1)

sameName :: T (S.First Int) -> ()
sameName TFirst = ()
sameName _ = ()

data R a b where R :: Coercible a b => R a b

representation :: R Int Bool -> ()
representation R = ()

representationOf :: R [a] (Maybe b) -> a -> ()
representationOf R _ = ()

data E a b where E :: E a a

occurs :: E a [a] -> a -> ()
occurs E x = ()

both :: E (a, b) a -> (a -> b) -> ()
both E g = ()

forAll :: E [a] [forall b. b -> a] -> ()
forAll E = ()

-- | The types' variables get their values here.
nested :: T a -> a -> Int
nested TInt n = let f :: (a ~ Bool) => a -> a
                    f x = x
                in n
nested _ _ = 0

inside :: T a -> T a -> ()
inside TInt t = case t of { TList y -> (); _ -> () }
inside _ _ = ()

type K :: k -> Type
data K a where
  K1 :: K Int
  K2 :: K Maybe
  K3 :: K 'True

kinds :: K (a :: Type) -> ()
kinds K1 = ()
kinds K2 = ()

kindsOf :: forall (a :: Type -> Type) . K a -> ()
kindsOf K3 = ()
kindsOf _ = ()

class C a where { m :: a -> T a -> () }

instance C Int where m x (TList y) = ()
                     m _ _ = ()

lambda = \ (x :: T Int) y -> case x of { TFun -> [y]; _ -> [] }
