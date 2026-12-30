{-# LANGUAGE PatternSynonyms #-}
{-# OPTIONS_GHC -Wno-unused-imports #-}
-- | Passes on whole modules, more than four of them: fhc sorts the names in scope by their qualifiers first then.
module Everything
    ( module Shapes
    , module Colours
    , module Everything
    , module Both
    , module Data.Char
    , module Data.Maybe
    , module OnlyQualified
    , module Data.Char
    , module Data.List
    , module Hidden
    , module Far
    , pattern Unit'
    , Colour (Red)
    ) where

import Colours
import qualified Colours as OnlyQualified
import Colours as Both (mix)
import Data.Char (toUpper, isSpace)
import Data.List as Both (sortBy, foldl')
import Data.List (nub)
import qualified Data.List
import Data.Foldable as Everything (toList)
import qualified Data.Functor as Far (void)
import Data.Maybe
import Data.Ord as Hidden ()
import Shapes hiding (Pair)
import Shapes as Both (Shape (Circle), Sized (Unit))

-- | Defined here.
data Own = Own { first :: Shape, second :: Colour }

class Drawn a where
    draw :: a -> [Own]
    draw _ = []

instance Drawn Own

own :: Own
own = Own Unit' (mix Red Green)
