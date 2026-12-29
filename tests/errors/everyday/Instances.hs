{-# LANGUAGE Haskell2010 #-}
module Instances where

import qualified Data.Map as Map

class Pretty a where
  pretty :: a -> String

instance Pretty String where
  pretty = id

instance Pretty (Map.Map String Int) where
  pretty = show

instance Pretty (Maybe Int) where
  pretty = show

type Name = [Char]

instance Pretty Name where
  pretty = id

instance Pretty a => Pretty a where
  pretty = pretty

instance (Show a, Pretty (f a)) => Pretty (Wrap f a) where
  pretty (Wrap x) = pretty x

data Wrap f a = Wrap (f a)

class Convert a b where
  convert :: a -> b
