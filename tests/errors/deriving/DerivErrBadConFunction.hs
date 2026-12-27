module DerivErrBadConFunction where

data T a = MkT (a -> Int)
  deriving (Functor, Foldable)

data U a = MkU (Int -> a)
  deriving (Functor, Foldable, Traversable)
