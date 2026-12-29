{-# LANGUAGE ExistentialQuantification #-}
module Far where
data Far a b = Far a b | forall c. Near c a | Mid { left :: a, right :: b }
data Deep f a = Deep (f a) | Down { more :: Deep f (f a) }
