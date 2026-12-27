module ParseHashLine where

-- Without CPP this is no directive.
#include "Words.h"

import Data.List (sort)

sorted :: [Int]
sorted = sort [3, 1, 2]
