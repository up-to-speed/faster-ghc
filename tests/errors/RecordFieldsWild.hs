{-# LANGUAGE RecordWildCards #-}
module RecordFieldsWild where

import Data.List (sortBy)

data Person = Person { name :: String, age :: Int }

data Pet = Pet { petName :: String, owner :: Person }

data Plain = Plain Int Int

make :: Person
make = Person { name = "a", agee = 3 }

read' :: Person -> String
read' Person { nam = n } = n

wrongRecord :: Person
wrongRecord = Person { petName = "x" }

twice :: Person
twice = Person { name = "a", name = "b" }

twiceIn :: Person -> String
twiceIn Person { name = a, name = b } = a ++ b

unknown :: Person
unknown = Persn { name = "a" }

pun :: Person -> String
pun Person { name } = name

wild :: Plain -> Int
wild Plain { .. } = 1

wildMake :: Plain
wildMake = Plain { .. }

wildUnknown :: Plain
wildUnknown = Plan { .. }

twiceUpdate :: Person -> Person
twiceUpdate p = p { age = 1, age = 2 }

punUpdate :: Person -> Person
punUpdate p = p { age }

both :: Pet -> Pet
both p = p { petName = "x", age = 1 }
