{-# LANGUAGE Haskell2010, BangPatterns, DataKinds, ExplicitForAll, NamedFieldPuns, PatternSynonyms, PolyKinds, RecordWildCards, TypeFamilies, TypeOperators #-}
{-# OPTIONS_GHC -Wmissing-import-lists -Wimplicit-prelude -Wforall-identifier -Wunticked-promoted-constructors -Wterm-variable-capture #-}
{-# OPTIONS_GHC -Wcompat-unqualified-imports -Wunused-packages -Wredundant-record-wildcards -Wunused-record-wildcards -Wincomplete-export-warnings #-}
-- What the renamer warns about names.
module Names
  ( module Names, module Data.Maybe, module Data.Void, Kind(..), Kind(On), Empty(..), wild, wild, Pair(..), forall ) where

import Data.Kind
import Data.List
import qualified Data.Map
import qualified Data.IORef as R
import Data.Maybe ()
import Data.Void hiding (Void, noSuchThing, absurd)
import Data.Char (ord, Char(..))
import Old
import Prelude hiding (Bool(False), nothing)

data Kind = On | Off
type Empty = Int

data Pair (a :: Kind) = Pair { left, right :: Int }

type L = '[ 'On, Off ]
type M = [ On, Off ]
type P = '( 'On, On)

wild :: Pair a -> Int
wild Pair { left, .. } = left

all_ :: Pair a -> Int
all_ Pair { left = l, right = r, .. } = l + r

made :: Int -> Int -> Pair a
made left right = Pair { .. }

named :: Pair a -> Int
named Pair { left = l, .. } = l + right

forall :: Int
forall = 1

a :: Int
a = 2

captured :: a -> a
captured x = x

quantified :: forall b c. b -> b
quantified x = x

local :: Int -> Int
local x = let y = x; z = 3; f 0 = z in let x = 1 in case x of { q | _ : _ <- [q] -> 2; _r -> old + older }

pat, _pat :: Int
(pat, _pat) = (1, 2)

nested :: Maybe Int -> Int
nested m = let Just _ = m; ~_ = m; !_ = m in partial [1]

shape :: Shape -> Int
shape s = radius s + size s + foldl' (+) 0 [ord 'c'] + unused (Circle { radius = 1, colour = 2 })
  where unused _ = 1; unusedToo = 2

pattern Two :: Int
pattern Two = 2

instance C Shape where size _ = 1
instance C (Pair a) where { size = other where { other _ = 1; another = 2 } }

go :: Int -> R.IORef Int -> Bool'
go 0 _ = True'
go n r = go (n - 1) r

data Bool' = True' | False'
