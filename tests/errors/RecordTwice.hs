module RecordTwice where

data Twice = Twice { same :: Int, same :: Bool }

data Two = Two { left :: Int } | Three { left :: Bool, right, right :: Int }

data Person = Person { name :: String }
data Animal = Animal { name :: String }
