-- flags: -haddock -Winvalid-haddock -Werror=missing-methods
-- | The module
module HaddockComments
  ( -- * A heading
    one -- ^ Behind an export
    -- | Between exports
  , T (..)
  ) where

-- | Before the imports
import Data.List (sort -- ^ in an import
  )
-- | Behind an import
import Data.Char

-- | The first of two
-- $named
-- | The second of two
one :: Int -- ^ of the result
one = {- | in an expression -} 1 -- ^ behind a value
  where
    -- | of a local thing
    two = 2 {-^ behind a local thing -}

-- | A type
-- | with another comment
data T
  -- | A constructor
  = A -- ^ behind it
      Int -- ^ the argument
      -- ^ once more
  | B { -- | A field
        b :: Int -- ^ the same field
      , c :: [Char] } -- ^ behind the record
  | C {} -- ^ of nothing
  | Int -- ^ left
    :+ -- | operator
    Int -- | right
  -- ^ at the end
  deriving (Eq -- ^ of a class
    , Show)

-- | A class
class K a where
  -- | A method
  k :: a -- ^ its type
    -> a -- ^ its result
    -- ^ and again
  -- | of nothing in the class

-- ^ Behind the class
instance K Int where
  -- | A comment on a method's equation
  k = id -- ^ behind it

-- | At the end
