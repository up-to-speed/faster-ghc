module Nest where

import {-# SOURCE #-} Egg
import A.Inner; import {-# SOURCE #-} Side (side)
import Hen

nest :: ([Egg], [Hen], Int)
nest = ([], [], inner + side)
