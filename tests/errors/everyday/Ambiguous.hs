module Ambiguous where

import Data.Typeable
import Text.Printf
import Text.Read

a :: String
a = show (read "3")

b :: Bool
b = null (mempty)

c :: IO ()
c = printf "%d %s\n" 3 "x" 'c' True

d :: String
d = printf "%d" (3 :: Int) (Just 4)

e = readMaybe "3"

f :: IO ()
f = print []

g :: IO ()
g = print (fromIntegral 3 + realToFrac 4.5)

h :: IO ()
h = mapM_ print (sequence [])

class Default a where def :: a

i :: Int
i = const 3 def

j = typeRep undefined

k :: Int
k = length (traverse id mempty)
