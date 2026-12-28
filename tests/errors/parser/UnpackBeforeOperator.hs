{-# LANGUAGE TypeOperators #-}
module UnpackBeforeOperator where

data a + b = Plus a b

data T = T { sum :: {-# UNPACK #-} + Int }
