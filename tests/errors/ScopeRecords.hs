module ScopeRecords where

import Data.List (sortBy)
import Data.Monoid

data Person = Person { name :: String, age :: Int }

data Pet = Pet { petName :: String, owner :: Person }

make :: Person
make = Person { name = "a", agee = 3 }

older :: Person -> Person
older p = p { ag = age p + 1 }

read' :: Person -> String
read' Person { nam = n } = n

wrongRecord :: Person
wrongRecord = Person { petName = "x" }

both :: Pet -> Pet
both p = p { petName = "x", age = 1 }

none :: Person -> Person
none p = p { sortBy = 1 }

twice :: Person
twice = Person { name = "a", name = "b" }

twiceIn :: Person -> String
twiceIn Person { name = a, name = b } = a ++ b

twiceUpdate :: Person -> Person
twiceUpdate p = p { age = 1, age = 2 }

unknown :: Person
unknown = Persn { name = "a" }

wrapped :: Sum Int -> Int
wrapped s = getSun s
