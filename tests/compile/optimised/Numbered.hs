-- A field that nobody uses, in the unfolding of a function of Spans.hs. GHC makes a variable for it and asks whether that is a coercion. So it reads the equation that gives the field's type,
-- and what the synonym on its right side means.
module Numbered (numbered) where

import Spans (Binding, Tree, numberOf)

numbered :: Binding Tree -> [Int] -> [Int]
numbered b = map (\x -> numberOf b x + 1)
