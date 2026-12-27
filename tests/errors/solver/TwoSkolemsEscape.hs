module TwoSkolemsEscape where

data T = forall a b. MkT a b

f t = g (case t of MkT a b -> (a, b))

g _ = ()
