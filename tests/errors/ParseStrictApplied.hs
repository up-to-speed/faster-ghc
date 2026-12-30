module ParseStrictApplied where

-- The sign belongs to the constructor alone.
f x = a
  where
    (!Just a) = x
