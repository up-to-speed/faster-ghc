-- flags: -frefinement-level-hole-fits=2 -fmax-refinement-hole-fits=5
-- Functions that fit into a hole once they have one or two arguments. Those that lack fewer of them come first.
module HoleFitsLackingArguments where

data Shape = Circle Double | Square Double

total :: [Double] -> Double
total sizes = _ sizes

pick :: Maybe Shape -> Shape
pick m = _pick (Circle 1) m
