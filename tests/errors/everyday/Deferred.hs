-- flags: -fdefer-type-errors
module Deferred where

a :: Int
a = "x"

b = missing 3

c :: IO ()
c = do
  print (1 + True)
  putStrLn 3

d :: Show a => a -> String
d x = show (x == x)
