module Mutual where

isEven 0 = True
isEven n = isOdd (n - 1)

isOdd 0 = "no"
isOdd n = isEven (n - 1)

loop x = loop

grow xs = grow [xs]

self f = f f

pair x = (x, pair)

fix' f = f (fix' f) f
