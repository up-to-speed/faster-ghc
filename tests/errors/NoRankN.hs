{-# LANGUAGE Haskell2010 #-}
module NoRankN where

f :: (forall a. a -> a) -> Int
f _ = 1

g :: Int -> (Show a => a) -> Int
g _ _ = 1

type T = forall a. a -> a

data D = D (forall a. a)
