module TwinsUser where

import {-# SOURCE #-} Twins

use :: a -> Box a
use x = Box (Just x)

shown :: Eq a => Box a -> String
shown b = if b == b then show b else ""
