{-# LANGUAGE GADTs, PatternSynonyms, TypeFamilies, TypeOperators #-}
{- |
Module      : Comments
Description : Comments for Haddock in all places that GHC knows

About the module as a whole: 'Figure', @other@ things, 'fromMaybe' and 'Data.Maybe.isJust'.
-}
module Comments
  ( -- * Figures
    -- | Before an item, about 'Figure'
    Figure (..)
  , area -- ^ Behind an item
    -- ** Smaller ones
    -- $named
  , Measured (..)
  , Shown (..)
  , module Data.Maybe
    -- | At the end
  ) where

import Data.Maybe

-- $named
-- A named text about 'area', 'Round' and 'nothing',
-- on two lines with ü and 'Figure'

-- | A figure, which 'area' measures
data Figure
  = -- | A circle with a 'Double'
    Round Double
  | Box -- ^ A box
      Double -- ^ how wide
      (Maybe Double) -- ^ how high, or 'Nothing'
  | Named
      { name :: String -- ^ the name, a 'String'
      , inner, outer :: Figure
        -- ^ what is in it and around it, see 'Figure'
      , -- | before a field
        size :: !Int
      }
  | Int :+ Int -- ^ two numbers
  deriving ( Eq -- ^ equal
           , Show)

-- * A heading among declarations

-- | The area of a 'Figure'
area ::
  Figure -- ^ the 'Figure'
  -> Double -- ^ its 'area'
area (Round r) = r * r * pi
area (Box a b) = a * fromMaybe a b
area _ = 0
-- ^ and after its equations

{-| A type with 'Show' in its constructor -}
data Shown a where
  -- | With a 'Show'
  Shown
    :: Show a
    => a -- ^ what to 'show'
    -> Shown a -- ^ the whole
  -- | With a field
  Held :: { held :: a -- ^ what is held
          } -> Shown a

-- | A class
class Measured a where
  -- | The measure, as 'area'
  measure
    :: a -- ^ this one
    -> Double
  measure _ = 0
  -- ^ after the method

-- | An instance
instance Measured Figure where
  -- | in an instance
  measure = area

-- | A family
type family Elem a
-- | for lists
type instance Elem [a] = a -- ^ its element

-- | A synonym
type Pair a = (a, a) -- ^ of two, '(,)' and 'Pair'

-- | A pattern
pattern Nought :: Int -- ^ a number
pattern Nought = 0

-- | For every type
same :: forall a b. (Eq a, a ~ b)
     => a -- ^ one
     -> (a -> b) -- ^ a function
     -> Bool
same x f = x == f x

-- | Before nothing at all, about 'same'
