module ScopeTypes (Colour (..), area) where

import qualified Data.Map as Map
import Data.Maybe (fromMaybe)

data Colour = Red | Green | Blue
  deriving (Show, Eqq)

data Shape = Circle Doubel | Square Double

area :: Shpae -> Double
area (Circle r) = pi * r * r
area (Sqare s) = s * s

table :: Map.Mapp Int Colour
table = Map.empty

class Drawable a where
  draw :: a -> String

instance Drawabel Shape where
  draw _ = "shape"

instance Drawable Colour where
  draw _ = "colour"
  paint _ = "paint"

name :: Colour -> String
name c = case c of
  Red -> "red"
  Gren -> "green"
  Data.Colour.Blue -> "blue"

identity :: a -> b
identity x = x where
  other :: c -> Maybee c
  other = Just

type Pair a = (a, b)

data Tree a = Leaf | Node (Tree a) b (Tree a)

newtype Wrapped = Wrapped { unwrapped :: Text }

convert :: String -> text
convert = undefined

size :: Colour -> int
size _ = 3

single :: Set.Set Int
single = undefined
