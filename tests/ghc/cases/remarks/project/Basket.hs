module Basket where

import Hen

first (Hen (egg : _)) = egg
