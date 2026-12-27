{-# LANGUAGE PatternSynonyms, GADTs #-}
module PatternSynonymTypes where

data T a where
  MkT :: (Show b) => a -> b -> T a

pattern A :: a -> b -> T a
pattern A x y <- MkT x y

pattern B :: () => Show b => b -> T a
pattern B y <- MkT _ y

pattern C x <- MkT _ x

pattern D :: Int -> (Int, Int)
pattern D x = x

pattern E :: a -> Maybe a -> Maybe a
pattern E x <- Just x
