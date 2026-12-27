module Ropes (total, module Ropes.Macros) where

import Ropes.Calls (pulled, strength)
import Ropes.End
import Ropes.Fast (sumTo)
import Ropes.Knot
import Ropes.Literate (half)
import Ropes.Macros
import Ropes.Pattern
import Ropes.Quick (Load (..), heaviest, mean)
import Ropes.Spliced (squares)

total :: Int
total = pulled 3 + round (strength (-2)) + coils + sum squares + sumTo 4 + maybe 0 height (heaviest [Load (mean [1, 2]) 3, Load 2 1]) + half ropeLength + knots (Knot (End (Knot (End Loose))))

coils :: Int
coils = length [() | Coiled <- squares]
