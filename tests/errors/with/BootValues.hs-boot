module BootValues where

data Thing
data Hidden
data Absent
data Partly = Partly Int | More
instance Show Thing
instance Eq Thing
instance Ord Thing
same :: Int -> Int
different :: Int -> Bool
general :: a -> a
hidden :: Int
absent :: Int
field :: Thing -> Int
(<+>) :: Int -> Int -> Int
