{-# LANGUAGE ScopedTypeVariables #-}
module HoleInner where

outer :: forall a b. (Eq a, Show b) => [a] -> b -> [String]
outer xs b = inner xs
  where
    inner :: forall c. Eq c => [c] -> [String]
    inner cs = _go cs b
