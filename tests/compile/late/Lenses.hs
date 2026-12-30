{-# LANGUAGE GADTs, RankNTypes #-}
-- | Fields whose types are synonyms for something with a `forall` in it, applied to the constructor's own variables. The pattern checker looks at such fields when it asks whether the
-- constructor is possible. GHC replaces the synonym by its meaning then, and that substitution looks at all variables in the arguments, which gives them their numbers.
module Lenses where

type Lens s a = forall f. Functor f => (a -> f a) -> s -> f s
type Getter s a = Lens s a
type Pairs a b = [(a, b)]

data Field msg value where
  Plain :: Eq value => Int -> Lens msg value -> Field msg value
  Optional :: Lens msg (Maybe value) -> Field msg value
  Mapped :: (Ord key, Show entry) => Lens entry key -> Lens entry value -> Lens msg [(key, value)] -> Field msg entry

modify :: Field msg value -> value -> msg -> msg
modify (Plain _ _) _ = \ m -> m
modify (Optional _) _ = \ m -> m
modify (Mapped _ _ _) _ = \ m -> m

data Path s where
  Here :: Path s
  Through :: Getter s a -> Path a -> Path s
  Both :: Pairs a b -> Getter s a -> Getter s b -> Path s

depth :: Path s -> Int
depth p = case p of
  Here -> 0
  Through _ q -> 1 + depth q
  Both xs _ _ -> length xs

flat :: Path s -> Path s -> [Int]
flat Here Here = map (+ 1) [1]
flat (Through _ _) _ = [2]
flat _ _ = []
