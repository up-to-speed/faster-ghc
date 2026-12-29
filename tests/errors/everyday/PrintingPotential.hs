-- flags: -fprint-potential-instances -fshow-hole-constraints -frefinement-level-hole-fits=1
module PrintingPotential where

one = show (read "1")

two :: (Show a) => a -> String
two x = _ x

three :: [Int] -> Int
three xs = _ xs
