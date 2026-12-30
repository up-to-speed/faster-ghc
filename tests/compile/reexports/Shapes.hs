{-# LANGUAGE PatternSynonyms, TypeFamilies #-}
-- | What `Everything` passes on, in several ways.
module Shapes where

import Data.Kind (Type)

data Shape = Circle { radius :: Double } | Square { side :: Double }
    deriving (Eq, Show)

class Sized a where
    type Unit a :: Type
    data Box a
    area :: a -> Unit a
    area = undefined
    around :: a -> Double

instance Sized Shape where
    type Unit Shape = Double
    data Box Shape = Flat | Deep Double
    area (Circle r) = r * r * 3
    area (Square s) = s * s
    around _ = 1

pattern Unit' :: Shape
pattern Unit' = Square 1

infixr 5 +++
(+++) :: Shape -> Shape -> Shape
Circle a +++ Circle b = Circle (a + b)
_ +++ x = x

type Pair a = (a, a)
