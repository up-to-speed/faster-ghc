{-# LANGUAGE StaticPointers, ScopedTypeVariables #-}
-- Static forms, and what else moves to the top level because of the extension.
module Statics where

import Data.Typeable
import GHC.StaticPtr

double :: Int -> Int
double x = x * 2

plain :: StaticPtr (Int -> Int)
plain = static double

-- Its type variable becomes an argument.
same :: Typeable a => StaticPtr (a -> a)
same = static id

pick :: Bool -> StaticPtr (Int -> Int)
pick b = if b then static double else static (\x -> x + 1)

nested :: StaticPtr (StaticPtr (Int -> Int))
nested = static (static double)

table :: [(String, StaticPtr (Int -> Int))]
table = [("double", static double), ("square", static (\x -> x * x))]

local :: Int -> (StaticPtr (Int -> Int), Int)
local n = let p = static (\x -> x - 1) in (p, deRefStaticPtr p n)

through :: IsStatic p => p (Int -> Int)
through = static double

run :: StaticPtr (Int -> Int) -> String
run p = show (deRefStaticPtr p 3) ++ show (staticPtrInfo p) ++ show (staticKey p)
