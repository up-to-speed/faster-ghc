{-# LANGUAGE BangPatterns, EmptyCase, EmptyDataDecls, Haskell2010, PatternSynonyms, TupleSections, TypeFamilies, TypeOperators #-}
{-# LANGUAGE FlexibleContexts, FlexibleInstances, MultiParamTypeClasses, QuantifiedConstraints, UndecidableInstances, UndecidableSuperClasses, GADTs, ScopedTypeVariables, RankNTypes #-}
{-# OPTIONS_GHC -Wno-unused-do-bind -Wwrong-do-bind -fmax-pmcheck-models=2 -fmax-uncovered-patterns=1 -dppr-user-length=3 -Wredundant-constraints #-}
-- What needs other options than the rest.
module Others () where

import Data.Type.Equality
import qualified Old as O hiding (old)

data Void

data Colour = Red | Green | Blue

statements :: IO ()
statements = do
  return (print 'a')
  Just <$> print 'b'
  return ()

maybes :: Maybe ()
maybes = do { return (Just 'a'); return 'b'; Just () }

depth :: String
depth = let f x = x in show (f (f (f (f (f 2)))))

impossible :: Void -> Int
impossible !_ = 1

none :: Void -> Int
none v = case v of {}

some :: Colour -> Int
some c = case c of {}

many :: Colour -> Colour -> Colour -> Int
many Red Green _ = 1
many Green _ Blue = 2
many _ Red Red = 3
many Blue Blue _ = 4

one, two :: Colour -> Colour -> Int
one Red Red = 1
two Red _ = 1

deep :: [[[[[[Int]]]]]] -> Int
deep [[[[[[0]]]]]] = let f x = f (f (f (f (f (f x))))) in f 1

pattern R, G, B :: Colour
pattern R = Red
pattern G = Green
pattern B = Blue
{-# COMPLETE R, G #-}
{-# COMPLETE R, B #-}

complete :: Colour -> Int
complete R = 1

class Measured a where
  measure :: a -> Int

{-# NOINLINE keep #-}
keep :: Int -> Int
keep x = x

{-# RULES "keep/measure" forall x. keep (measure (x :: Int)) = x #-}
instance Measured Int where measure = id

class c => Exactly c
instance c => Exactly c
class c => Implies c

data Dict c = c => Dict

anything :: forall c. Dict c
anything = go
  where
    go :: (Exactly (Implies c) => Implies c) => Dict c
    go = Dict

refl :: Int :~: Bool -> Int
refl Refl = 1

family' :: (a ~ Int, b ~ a, Show b, O.C b) => a -> b -> Int
family' x _ = O.size x
