-- | A dictionary that the whole module shares stands in a loop with the module's own instances. GHC breaks the loop at the dictionary: where it looks for the
-- place, that use of an instance has no pragma yet. The place decides the order of the functions in the object.
module Breakers (Expr (..), Import (..), Hashed (..), Kind (..), Url (..), samples) where

import Fields

data Expr a = Embed a | Pair (Expr a) (Expr a)
data Import = Import Hashed Bool
data Hashed = Hashed (Maybe Bool) Kind
data Kind = Local Bool | Remote Url | Missing
data Url = Url Bool (Maybe (Expr Import))

instance Gen a => Gen (Expr a) where
  gen n = if n < 2 then Embed (gen n) else Pair (gen (n - 1)) (gen (n - 2))
  smaller (Embed a) = map Embed (smaller a)
  smaller (Pair a b) = a : b : [Pair c d | c <- smaller a, d <- smaller b]

instance Gen Url where
  gen n = let deep = n > 3 && odd n || n == 2 in Url (deep || gen n) (if deep then gen (n - 1) else Nothing)
  smaller (Url b _) = [Url c Nothing | c <- smaller b]

instance Gen Kind where
  gen n = case n `mod` 3 of
    0 -> Local (gen n)
    1 -> Remote (gen (n - 1))
    _ -> Missing
  smaller = through
    (\k -> case k of { Local b -> Left (Field b); Remote u -> Right (Left (Field u)); Missing -> Right (Right (Field False)) })
    (either (\(Field b) -> Local b) (either (\(Field u) -> Remote u) (const Missing)))

instance Gen Hashed where
  gen n = Hashed (gen n) (gen (n - 1))
  smaller = through (\(Hashed h k) -> (Field h, Field k)) (\(Field h, Field k) -> Hashed h k)

instance Gen Import where
  gen n = Import (gen n) (gen (n + 1))
  smaller = through (\(Import h b) -> (Field h, Field b)) (\(Field h, Field b) -> Import h b)

-- | The dictionary for this type is made here, and the instance for 'Url' takes the same one.
samples :: [Expr Import]
samples = concatMap smaller [gen 5, gen 6]
