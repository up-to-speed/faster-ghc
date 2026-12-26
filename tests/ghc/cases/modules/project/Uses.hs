module Uses where
import NoConstraint
class C m where
  g :: m -> Int
  g _ = f 1
h :: N => Int
h = 1
class D m where
  k :: m -> Int
  k _ = h
