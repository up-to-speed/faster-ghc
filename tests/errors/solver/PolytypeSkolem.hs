module PolytypeSkolem where

f :: Maybe a -> (forall b. b -> b) -> Bool
f m g = m == Just g
