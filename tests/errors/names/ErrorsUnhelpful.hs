-- flags: -fno-helpful-errors
-- No names that are like those that nobody knows
module ErrorsUnhelpful where

import Data.List (sort)

size :: Integr -> Int
size = lenght
