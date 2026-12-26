{-# LANGUAGE Haskell2010 #-}
-- What other modules here use, with pragmas that warn whoever does.
module Old {-# DEPRECATED ["Use New instead.", "It has everything."] #-}
  ( old, partial, older, Shape(..), T(..), Colour(..), C(..), size ) where

{-# DEPRECATED old "Say new." #-}
old, older :: Int
old = 1
older = 2

{-# WARNING older ["Very", "old \"indeed\""] #-}

{-# WARNING in "x-partial" partial "It crashes." #-}
partial :: [a] -> a
partial (x : _) = x
partial [] = error "partial"

data Shape = Circle { radius :: Int, colour :: Int } | Square { side :: Int }

data T = MkT Int | Other
{-# DEPRECATED Other "No others." #-}

data Colour = Red | Green | Blue deriving (Eq, Show)

class C a where
  size :: a -> Int
{-# DEPRECATED size "Measure it." #-}
