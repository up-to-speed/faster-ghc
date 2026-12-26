module RecordUpdate where

import Data.List (sortBy)

data Person = Person { name :: String, age :: Int }

data Pet = Pet { petName :: String, owner :: Person }

none :: Person -> Person
none p = p { sortBy = 1 }
