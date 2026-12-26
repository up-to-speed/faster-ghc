{-# LANGUAGE GADTs, PatternSynonyms #-}
{-# OPTIONS_HADDOCK show-extensions, prune  #-}
-- | The header of the page, which mentions 'Tree', `M.fromList`, 'leaf' and 'nowhere'.
--
-- Its second paragraph has a tab:	'grow', and an umlaut: ü 'size'.
-- It doesn't mean 'module' or '->'.
module Page
  ( -- * Trees
    -- | What trees are.
    Tree (..), Size, -- ^ nobody hears this
    -- ** Making them
    leaf, grow
  , -- $details
    -- *** Deep
    Shape (area, name), Named
    -- $unknown
  , module M
  , module Page
  , module Data.Maybe
    {-| A nested one in the list -}
  , pattern Pair
  , module M
    -- | The last one
  ) where

import qualified Data.Map as M
import Data.Maybe (Maybe (..), fromMaybe)
import qualified Data.Maybe as M (mapMaybe)
import Data.List as M (sortBy, sortOn)

-- * A heading that no export list has

-- | A tree of things
data Tree a
  = Leaf a -- ^ One thing
  | -- | Two trees
    Fork (Tree a) (Tree a)
  -- | None
  | Empty

-- $details
-- The details of 'Tree' and of 'M.sortOn'.
--
-- They have two paragraphs.

-- | How large it is
type Size = Int

-- | Makes a 'Leaf'.
leaf :: a -> Tree a
leaf = Leaf

-- | Puts one next to it.
grow
  :: a -- ^ what to put there
  -> Tree a
  -- ^ where to put it
  -> Tree a -- ^ the larger one
grow x t = Fork (Leaf x) t
-- ^ And this belongs to 'grow', too.

size :: Tree a -> Size
size (Leaf _) = 1
size (Fork a b) = size a + size b
size Empty = 0

-- | Things with an area
class Shape a where
  -- | The area
  area :: a -> Double
  name :: a -> String -- ^ its name
  hidden :: a -> ()
  hidden _ = ()

-- $details
-- A second one with the same name

{- | A pair,
   in two lines
-}
pattern Pair :: a -> b -> (a, b)
pattern Pair a b = (a, b)

newtype Named = Named { called :: String {- ^ how it is called -} }
