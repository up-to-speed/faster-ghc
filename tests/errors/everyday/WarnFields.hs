-- flags: -Wall -Wpartial-fields -Wmissing-exported-signatures -Wmissing-local-signatures -Wmissing-deriving-strategies
module WarnFields where

data Config
  = Config { host :: String, port :: Int }
  | Default
  deriving (Show)

make = Config { host = "a" }

strict = S { s1 = 3 }

data S = S { s1 :: Int, s2 :: Bool }

local x = let f y = y in f x
