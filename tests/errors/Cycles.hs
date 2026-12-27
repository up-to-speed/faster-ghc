module Cycles where

type A = B
type B = Maybe C
type C = [A]

class D a => E a
class E a => D a

class F a => F a

type G = G

class (H a) => I a
type H a = I a
