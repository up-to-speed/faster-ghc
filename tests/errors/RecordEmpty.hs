module RecordEmpty where

data Person = Person { name :: String, age :: Int }

empty :: Person -> Person
empty p = p { }

later :: Int
later = notThere
