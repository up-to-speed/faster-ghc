-- | The file ends in the column of the class's declarations, without a newline: GHC counts a semicolon there to the class.
module Ends (Sized (..)) where

-- | Things with a size
class Sized a where
  -- | How big it is
  size :: a -> Int
  size _ = 1
  