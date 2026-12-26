-- | Weights.
module Inner (Weight(..), heavier) where

-- | A weight in grams.
newtype Weight = Weight Int deriving (Eq, Ord, Show)

-- | Whether the first one is heavier.
heavier :: Weight -> Weight -> Bool
heavier = (>)
