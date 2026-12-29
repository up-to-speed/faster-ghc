{-# LANGUAGE GADTs #-}
-- | Strict fields whose types have existential variables, while complete sets of pattern synonyms are in scope. GHC tries those for every type, and compares it with the
-- synonym's only as far as both agree.
module Viewers where
import Views

data Rule r a where
  Symbol :: !(Maybe a) -> !(Rule r (a -> b)) -> Rule r b
  Call :: !(r a) -> !(Rule r (a -> b)) -> Rule r b
  Pure :: a -> Rule r a
  Many :: !(Rule r a) -> !(Rule r ([a] -> b)) -> Rule r b

data Cont a b where
  Leaf :: !(a -> b) -> Cont a b
  Node :: !(View c) -> !(Cont c b) -> Cont a b

rules :: Rule r a -> Int
rules rule = case rule of
  Symbol _ _ -> 1
  Call _ _ -> 2
  Pure _ -> 3
  Many _ _ -> 4

conts :: Cont a b -> Int
conts (Leaf _) = 0
conts (Node _ _) = 1
