{-# LANGUAGE PatternSynonyms, GADTs #-}
module PatternSynonymContexts where

-- The signature promises a constraint that the match doesn't give.
pattern Shown :: () => Show a => a -> Maybe a
pattern Shown x <- Just x

data Ordered a where
  Ordered :: Ord a => a -> Ordered a

pattern Counted :: Enum a => Show a => a -> Ordered a
pattern Counted x <- Ordered x

-- It leaves out one that the pattern needs.
pattern Answer :: Eq a => Maybe a
pattern Answer <- Just 42

data Number a where
  Number :: (Num a, Show a) => a -> Number a

-- It leaves out one that building the value needs.
pattern FortyTwo :: Eq a => Show a => Number a
pattern FortyTwo = Number 42

data T where
  MkT :: a -> T

pattern Both :: () => b ~ Bool => a -> b -> (b, T)
pattern Both x y = (y, MkT x)
