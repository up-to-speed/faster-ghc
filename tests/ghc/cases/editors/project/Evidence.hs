{-# LANGUAGE TypeFamilies, FlexibleContexts, ImplicitParams #-}
module Evidence where

type family Elem a
type instance Elem [a] = a
type Inner a = Elem [Elem a]

class Sized a where size :: a -> Int
instance Sized Int where size = id
instance Sized a => Sized [a] where size = sum . map size

-- What the solver rewrites has another type than what is bound.
given :: (Show a, Sized (Inner a)) => a -> Inner a -> Int
given _ y = size y

equal :: (Inner a ~ Elem a, Eq (Elem a)) => a -> Elem a -> Inner a -> Bool
equal _ x y = x == y

wanted :: [Int] -> Int
wanted xs = size (first xs) + size [xs]
  where
    first :: [b] -> Inner [b]
    first = foldr1 const

implicit :: (?depth :: Int) => Int
implicit = let ?depth = ?depth + 1 in ?depth
