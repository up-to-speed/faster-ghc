module Lid where
import {-# SOURCE #-} Held (Holds, Box)

data Lid a = Lid a | Open Box

close :: Holds a => a -> Lid a
close = Lid

class Opens f where open :: Holds a => f a -> Maybe a
instance Opens Lid where
  open (Lid a) = Just a
  open _ = Nothing
