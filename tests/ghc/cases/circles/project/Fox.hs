module Fox where

import {-# SOURCE #-} Hen

chooses :: [Hen] -> Int
chooses hens = maximum (map age hens)
