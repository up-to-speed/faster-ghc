-- | A synonym that newtypes of two other modules hold.
module Names where

newtype Counted s m a = Counted (s -> m (a, s))

newtype Plain a = Plain a

type Numbered s = Counted s Plain
