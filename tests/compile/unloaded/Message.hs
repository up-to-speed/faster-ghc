{-# LANGUAGE StrictData #-}
module Message (Message (..)) where

import Boxed
import Flake

data Message = Message { number :: Int, flakes :: Boxed (Flake Bool) }
