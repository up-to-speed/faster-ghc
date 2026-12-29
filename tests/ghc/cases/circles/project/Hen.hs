module Hen where

import {-# SOURCE #-} Egg

data Hen = Chick | Hen Int [Egg]

age :: Hen -> Int
age Chick = 0
age (Hen n _) = n

load :: Hen -> Int
load Chick = 0
load (Hen _ eggs) = sum (map weight eggs)

-- Enough to do that others could start before this module is done

data HenPart1 = HenA1 { henFirst1 :: Int, henSecond1 :: [Bool] } | HenB1 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data HenPart2 = HenA2 { henFirst2 :: Int, henSecond2 :: [Bool] } | HenB2 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data HenPart3 = HenA3 { henFirst3 :: Int, henSecond3 :: [Bool] } | HenB3 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data HenPart4 = HenA4 { henFirst4 :: Int, henSecond4 :: [Bool] } | HenB4 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data HenPart5 = HenA5 { henFirst5 :: Int, henSecond5 :: [Bool] } | HenB5 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data HenPart6 = HenA6 { henFirst6 :: Int, henSecond6 :: [Bool] } | HenB6 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data HenPart7 = HenA7 { henFirst7 :: Int, henSecond7 :: [Bool] } | HenB7 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data HenPart8 = HenA8 { henFirst8 :: Int, henSecond8 :: [Bool] } | HenB8 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)
