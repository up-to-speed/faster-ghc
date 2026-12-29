{-# LANGUAGE TypeFamilies, DataKinds, UndecidableInstances #-}
module TypeFamilies where

import Data.Kind

class Container f where
  type Elem f :: Type
  empty :: f
  insert :: Elem f -> f -> f
  toL :: f -> [Elem f]

instance Container [a] where
  type Elem [a] = a
  empty = []
  insert = (:)
  toL = id

fill :: Container f => [Int] -> f
fill = foldr insert empty

swapFirst :: (Container f, Container g) => f -> g -> g
swapFirst a b = insert (head (toL a)) b

type family Size a where
  Size Int = 'True
  Size Bool = 'False

only :: (Size a ~ 'True) => a -> a
only = id

used :: Char
used = only 'c'

usedToo :: Bool
usedToo = only True

ambiguous :: Elem f -> Int
ambiguous _ = 3
