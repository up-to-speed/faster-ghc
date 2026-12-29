-- | For "Breakers": without optimization none of this is inlined there, so its instances hand over whole dictionaries.
module Fields (Gen (..), Field (..), Fields (..), through) where

class Gen a where
  gen :: Int -> a
  smaller :: a -> [a]

instance Gen Bool where
  gen = even
  smaller b = [False | b]

instance Gen a => Gen (Maybe a) where
  gen n = if even n then Nothing else Just (gen (n `div` 2))
  smaller = maybe [] (map Just . smaller)

newtype Field a = Field a

class Fields f where
  count :: f -> Int
  parts :: f -> [f]

instance Gen a => Fields (Field a) where
  count _ = 1
  parts (Field a) = map Field (smaller a)

instance (Fields a, Fields b) => Fields (a, b) where
  count (a, b) = count a + count b
  parts (a, b) = [(c, b) | c <- parts a] ++ [(a, c) | c <- parts b]

instance (Fields a, Fields b) => Fields (Either a b) where
  count = either count count
  parts = either (map Left . parts) (map Right . parts)

through :: Fields f => (a -> f) -> (f -> a) -> a -> [a]
through to from = map from . parts . to
