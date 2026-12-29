module ScopeTypes where

import qualified Data.Map as Map

data Tree a = Leaf | Node (Tree a) b (Tree a)

type Env = Map String Int

class Pretty a where
  pretty :: a -> Text

instance Prety Int where
  pretty = show

convert :: Maybe Int -> Either Sting Int
convert = undefined

f :: Leaf -> Int
f _ = 3

newtype Wrapper = Wrapper { unwrap :: Set Int }

g :: Monoid' a => a -> a
g = id
