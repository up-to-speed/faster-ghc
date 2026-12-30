{-# LANGUAGE Haskell2010, RankNTypes, TemplateHaskell #-}
-- With Haskell 2010's rules for types of higher rank, each use of `twice` and `keep` gets a wrapper with variables of its own. GHC throws the checked body of a typed
-- quote away, so it never takes numbers for the wrappers in there. Those in a splice in the quote count, like those outside.
module DeepQuote where

import Language.Haskell.TH (Code, Q)

twice :: (forall a. a -> a) -> (Int, Bool) -> (Int, Bool)
twice f (x, y) = (f x, f y)

keep :: Int -> forall a. a -> a
keep _ x = x

quoted :: Code Q ((Int, Bool) -> (Int, Bool))
quoted = [|| \p -> twice (\x -> x) (twice (keep 1) p) ||]

spliced :: Code Q Int -> Code Q (Int, Bool)
spliced n = [|| twice (\x -> x) ($$(fst' (twice (keep 2)) n), True) ||]
  where
    fst' :: ((Int, Bool) -> (Int, Bool)) -> Code Q Int -> Code Q Int
    fst' f m = if snd (f (1, True)) then m else [|| fst (twice (keep 3) (3, False)) ||]

outside :: (Int, Bool) -> (Int, Bool)
outside = twice (\x -> x) . twice (keep 4)
