{-# LANGUAGE AllowAmbiguousTypes, DataKinds, FunctionalDependencies, NamedFieldPuns, RecordWildCards, OverloadedRecordDot, OverloadedRecordUpdate,
  RebindableSyntax #-}
-- | Updates of fields within fields: each becomes calls of the module's own @getField@ and @setField@.
module Dotted (Person (..), Address (..), Street (..), moved, renamed, several, punned, deep, shifted, emptied, chained, inDo, composed, HasField (..)) where

import Prelude

class HasField x r a | x r -> a where
  hasField :: r -> (a -> r, a)

getField :: forall x r a. HasField x r a => r -> a
getField = snd . hasField @x

setField :: forall x r a. HasField x r a => r -> a -> r
setField = fst . hasField @x

data Person = Person { name :: String, address :: Address, (+++) :: Int }
data Address = Address { street :: Street, city :: String }
data Street = Street { number :: Int, title :: String }

instance HasField "name" Person String where
  hasField r = (\x -> case r of Person { name = _, .. } -> Person { name = x, .. }, case r of Person { name } -> name)
instance HasField "address" Person Address where
  hasField r = (\x -> case r of Person n _ p -> Person n x p, case r of Person _ a _ -> a)
instance HasField "+++" Person Int where
  hasField r = (\x -> case r of Person n a _ -> Person n a x, case r of Person _ _ p -> p)
instance HasField "street" Address Street where
  hasField r = (\x -> case r of Address _ c -> Address x c, case r of Address s _ -> s)
instance HasField "city" Address String where
  hasField r = (\x -> case r of Address s _ -> Address s x, case r of Address _ c -> c)
instance HasField "number" Street Int where
  hasField r = (\x -> case r of Street _ t -> Street x t, case r of Street n _ -> n)
instance HasField "title" Street String where
  hasField r = (\x -> case r of Street n _ -> Street n x, case r of Street _ t -> t)

moved :: String -> Person -> Person
moved to p = p { address.city = to }

renamed :: Person -> Person
renamed p = p { name = p.name ++ "!" }

several :: Person -> Person
several p = p { address.street.number = p.address.street.number + 1, name = "N", (+++) = 3, address.city = "C" }

punned :: Person -> String -> Person
punned p city = p { address.city, name } where name = city

deep :: Person -> Int -> Person
deep p number = p { address.street.number }

shifted :: [Person] -> [Person]
shifted ps = [ p { address = p.address { street.title = "T" } } | p <- ps ]

emptied :: Person -> Person
emptied p = p {}

chained :: Person -> Person
chained p = (moved "X" p) { name = "Y" } { address.city = "Z" }

inDo :: IO Person -> IO Person
inDo get = do
  p <- get
  print p.address.street.number
  return p { address.street = Street { number = 1, title = p.name } }

-- | With spaces, the dot composes functions.
composed :: Person -> Int
composed = (.address.street.number) . emptied
