module Egg where

import {-# SOURCE #-} Hen

data Egg = Hatched | Egg Int (Maybe Hen)

weight :: Egg -> Int
weight (Egg n _) = n
weight _ = 0

mother :: Egg -> Int
mother (Egg _ (Just hen)) = age hen
mother _ = 0

-- Enough to do that others could start before this module is done

data EggPart1 = EggA1 { eggFirst1 :: Int, eggSecond1 :: [Bool] } | EggB1 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data EggPart2 = EggA2 { eggFirst2 :: Int, eggSecond2 :: [Bool] } | EggB2 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data EggPart3 = EggA3 { eggFirst3 :: Int, eggSecond3 :: [Bool] } | EggB3 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data EggPart4 = EggA4 { eggFirst4 :: Int, eggSecond4 :: [Bool] } | EggB4 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data EggPart5 = EggA5 { eggFirst5 :: Int, eggSecond5 :: [Bool] } | EggB5 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data EggPart6 = EggA6 { eggFirst6 :: Int, eggSecond6 :: [Bool] } | EggB6 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data EggPart7 = EggA7 { eggFirst7 :: Int, eggSecond7 :: [Bool] } | EggB7 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)

data EggPart8 = EggA8 { eggFirst8 :: Int, eggSecond8 :: [Bool] } | EggB8 Double (Maybe Char)
    deriving (Eq, Ord, Show, Read)
