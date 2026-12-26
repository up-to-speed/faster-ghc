{-# LANGUAGE DataKinds, Haskell2010, TypeFamilies, TypeOperators #-}
{-# OPTIONS_GHC -Wtabs -Woperator-whitespace -Woperator-whitespace-ext-conflict -Wprepositive-qualified-module #-}
-- What the lexer and the parser warn about.
module Lexer ( f, g, h, i, Kind, Wide, type (Lexer.*) ) where

import qualified Data.List
import qualified Data.Map as M
import Data.Kind (Type)

{-# LANGUAGE Arrows #-}
{-# INLNE f #-}
{-# FOO bar #-}

f :: Int -> Int -> Int
f x y =	x % y	where
	a % b = a + Data.List.length [b]

g :: (Int -> Int) -> Int -> Int
g k x = k $x

h :: Int -> Int -> Int
h a b = a+ b + a +b + (a*b)

i :: M.Map Int Int
i = M.empty

type family (*) a b where { (*) a b = Either b a }

type Kind = *

type Wide = Type -> *
