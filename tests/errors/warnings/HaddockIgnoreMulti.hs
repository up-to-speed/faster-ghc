-- flags: -haddock -Winvalid-haddock
module HaddockIgnoreMulti where

data T
  -- | The first.
  = A
  -- | About B.
  | {-^ About A. -} B
