-- flags: -Wall -Wmissing-local-signatures
{-# LANGUAGE PartialTypeSignatures #-}
-- Types that nothing determines keep a name of their own in warnings.
module UnknownTypesShown where

data Pair a b = Pair { one :: a, two :: b, three :: Maybe a }

wildcard :: ()
wildcard = const () (\x -> let y :: _; y = x in y)

inside :: ()
inside = const () (let z :: Maybe _; z = Nothing in z)

given :: Int -> ()
given n = const () (\x -> (x :: _, n))

local :: ()
local = const () (\x -> let f y = (x, y) in f)

later :: Bool
later = (\x -> let g y = [(x, y)] in map fst (g ()) == "x") 'x'

fields :: ()
fields = const () (let p = Pair { two = 'x' } in p)

known :: Bool
known = (\p -> one p == 'x') (Pair { two = 'y' })
