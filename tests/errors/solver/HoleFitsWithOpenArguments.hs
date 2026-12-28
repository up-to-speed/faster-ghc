-- flags: -frefinement-level-hole-fits=1 -fabstract-refinement-hole-fits -fno-show-hole-matches-of-hole-fits
-- Also functions of whose argument nobody knows the type
module HoleFitsWithOpenArguments where

import Prelude (Bool, Int, const, id, not, ($), (.))

yes :: Int -> Bool
yes = _
