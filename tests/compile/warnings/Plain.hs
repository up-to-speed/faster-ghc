{-# LANGUAGE FlexibleContexts, Haskell2010, InstanceSigs, TypeOperators #-}
{-# OPTIONS_GHC -Wall-missed-specialisations -Wmissing-home-modules -Wmissing-safe-haskell-mode -Winferred-safe-imports #-}
-- What the type checker warns about without local type equalities, and instances that aren't canonical.
module Plain (simplify, evaluate, State (..), Text (..), same) where

import Gadt

simplify :: Eq [a] => a -> a -> Bool
simplify x y = [x] == [y]

evaluate :: Value a -> Value a -> Bool
evaluate (Number n) (Number m) = n == m
evaluate _ _ = False

same :: (a ~ Int) => a -> Int
same x = x

newtype State s a = State { runState :: s -> (a, s) }

instance Functor (State s) where
  fmap f (State g) = State (\s -> let (a, s') = g s in (f a, s'))

instance Applicative (State s) where
  pure = return
  State f <*> State g = State (\s -> let { (h, s') = f s; (a, s'') = g s' } in (h a, s''))
  (*>) = (>>)

instance Monad (State s) where
  return :: a -> State s a
  return a = State (\s -> (a, s))
  State g >>= f = State (\s -> let (a, s') = g s in runState (f a) s')
  (>>) :: State s a -> State s b -> State s b
  m >> k = m >>= \_ -> k

newtype Text = Text String

instance Semigroup Text where
  (<>) = mappend

instance Monoid Text where
  mempty = Text ""
  mappend (Text a) (Text b) = Text (a ++ b)
