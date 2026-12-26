module Use where

import GHC.StaticPtr
import Statics

twice :: Int -> Int
twice = deRefStaticPtr plain . deRefStaticPtr plain

names :: [String]
names = map fst table ++ [run (pick True)]
