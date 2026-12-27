module TypeAsConstructor where

import Data.Map (Map)

data Shape = Circle Double | Square Double

unit :: Shape
unit = Shape 1

table :: Map Int Int
table = Map

number :: forall a. Num a => a -> a
number x = a + x
