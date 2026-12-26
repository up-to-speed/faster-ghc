module Plain where

import Data.Char (toUpper)

-- * First

-- | Loud 'String's, see 'toUpper'
shout :: String -> String
shout = map toUpper

-- ** Below the first
--not a part of it

-- $named Something about 'shout'
--   and more, with "Plain" and 'Plain.quiet'

quiet, silent :: String -> String -- ^ both of them
quiet = id
silent = const ""

-- | Before a definition without a signature
answer = 42 :: Int -- ^ behind it

-- | One comment
-- | goes on here

-- | Another one
-- (goes on)
class Plain a where
  -- * Not a heading here
  -- | The first
  one :: a
  -- | Too far left for the class, too far right for the module?
  two :: a
  -- ^ The second
    -- | Wrong column

-- *Second*
data T = T { x, y :: Int -- ^ coordinates
           , z :: Int
           } -- ^ after the brace

(<+>) :: T -> T -> T
a <+> b = T (x a + x b) (y a + y b) 0
infixl 6 <+>
-- ^ about the fixity

-- | At the end, for nobody
